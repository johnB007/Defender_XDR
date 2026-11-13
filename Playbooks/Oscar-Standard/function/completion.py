"""Post verification effects. Never equate mail submission with delivery."""
import hashlib
import html
import json
import os
import re
import time
import uuid
from datetime import datetime, timedelta, timezone
from urllib.parse import quote

import requests
from azure.storage.blob import BlobSasPermissions, generate_blob_sas

from oscar import GateError, identifier


class Completion:
    def __init__(self, store, clock=time.time):
        self.store, self.config, self.clock = store, store.config, clock
        self.enabled = os.environ.get("OSCAR_COMPLETION_ENABLED", "false") == "true"
        self.session = requests.Session()
        self.session.trust_env = False
        if not self.enabled:
            return
        commercial = self.config.cloud == "AzureCloud"
        self.graph = "https://graph.microsoft.com" if commercial else "https://graph.microsoft.us"
        if self.config.cloud == "AzureUSGovernmentDoD":
            self.graph = "https://dod-graph.microsoft.us"
        self.arm = "https://management.azure.com" if commercial else "https://management.usgovcloudapi.net"
        self.mailbox = identifier(os.environ["OSCAR_MAILBOX_ID"], r"[a-fA-F0-9-]{36}")
        self.recipients = json.loads(os.environ["OSCAR_RECIPIENTS"])
        if (not isinstance(self.recipients, list) or not 1 <= len(self.recipients) <= 10
                or any(not isinstance(v, str) or not re.fullmatch(r"[A-Za-z0-9._+%-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}", v)
                       for v in self.recipients)):
            raise GateError("Reviewed mail recipients required")
        # Targets are reviewed deployment configuration, never request payload.
        self.targets = json.loads(os.environ.get("OSCAR_CASE_TARGETS", "{}"))
        self.case_machine = os.environ.get("OSCAR_CASE_MACHINE_ID", "")
        if set(self.targets) - {"alert", "incident", "sentinel"}:
            raise GateError("Unknown case target")
        for kind in ("alert", "incident"):
            if kind in self.targets:
                identifier(self.targets[kind], r"[A-Za-z0-9_.-]{1,256}")
        if "sentinel" in self.targets:
            identifier(self.targets["sentinel"],
                       r"/subscriptions/[a-fA-F0-9-]{36}/resourceGroups/[A-Za-z0-9_.()-]+"
                       r"/providers/Microsoft\.OperationalInsights/workspaces/[A-Za-z0-9_-]+"
                       r"/providers/Microsoft\.SecurityInsights/incidents/[a-fA-F0-9-]{36}")

    def close(self):
        self.session.close()

    def request(self, method, origin, path, body=None, empty=False):
        token = self.store.credential.get_token(origin + "/.default").token
        with self.session.request(method, origin + path, json=body,
                                  headers={"Authorization": "Bearer " + token},
                                  timeout=(15, 60), allow_redirects=False) as response:
            if response.status_code not in (200, 201, 202, 204):
                raise GateError("Completion service rejected request")
            return {} if empty or response.status_code in (202, 204) else response.json()

    def tag(self, state):
        binding = json.dumps(state["binding"], sort_keys=True).encode()
        return "Oscar verified " + hashlib.sha256(binding).hexdigest()

    def mail_readback(self, state):
        subject = self.tag(state)
        path = ("/v1.0/users/" + self.mailbox + "/mailFolders/sentitems/messages?"
                + "$filter=" + quote("subject eq '" + subject + "'", safe="")
                + "&$select=id,subject,body,toRecipients&$top=20")
        value = self.request("GET", self.graph, path)
        if value.get("@odata.nextLink"):
            raise GateError("Mail reconciliation exceeded exact match limit")
        found = [m for m in value.get("value", []) if m.get("subject") == subject]
        if len(found) > 1:
            raise GateError("Duplicate mail correlation requires reconciliation")
        if not found:
            return None
        recipients = sorted(r["emailAddress"]["address"].lower() for r in found[0]["toRecipients"])
        if recipients != sorted(r.lower() for r in self.recipients):
            raise GateError("Mail recipient readback differs")
        if any(p["sha256"] not in found[0].get("body", {}).get("content", "") for p in state["receipts"]):
            raise GateError("Mail evidence readback differs")
        return {"messageId": found[0]["id"], "state": "SentItemsVerified", "deliveryVerified": False}

    def send(self, state):
        now = datetime.now(timezone.utc)
        expiry = now + timedelta(hours=24)
        key = self.store.blobs.get_user_delegation_key(now - timedelta(minutes=5), expiry)
        items = []
        for part in state["receipts"]:
            name = state["binding"]["jobId"] + "/" + part["name"]
            token = generate_blob_sas(
                self.store.blobs.account_name, self.config.evidence_container, name,
                user_delegation_key=key, permission=BlobSasPermissions(read=True),
                start=now - timedelta(minutes=5), expiry=expiry, protocol="https")
            url = (self.config.blob + "/" + self.config.evidence_container + "/"
                   + quote(name, safe="/") + "?" + token)
            items.append("<p><a href=\"" + html.escape(url, quote=True) + "\">"
                         + html.escape(part["name"]) + "</a><br>" + str(part["lengthBytes"])
                         + " bytes<br>SHA256: " + part["sha256"] + "</p>")
        content = ("<html><body><h1>Oscar results verified</h1><p>"
                   + html.escape(state["binding"]["device"]) + "</p>"
                   + "".join(items) + "<p>Read only links expire after 24 hours. "
                   "Keep both parts. Archive opening is not verified for this run. "
                   "Evidence remains held. No deletion is scheduled.</p></body></html>")
        self.request("POST", self.graph, "/v1.0/users/" + self.mailbox + "/sendMail",
                     {"message": {"subject": self.tag(state),
                                  "body": {"contentType": "HTML", "content": content},
                                  "toRecipients": [{"emailAddress": {"address": v}} for v in self.recipients]},
                      "saveToSentItems": True}, empty=True)

    def comment(self, state, kind, create):
        text = (self.tag(state) + ". Both original archive parts passed independent Blob SHA256 readback. "
                "Results mail verified in Sent Items; delivery and archive opening not verified. Evidence held.")
        target = self.targets[kind]
        if kind == "sentinel":
            comment_id = str(uuid.uuid5(uuid.NAMESPACE_URL, target + "\n" + text))
            path = target + "/comments/" + comment_id + "?api-version=2024-03-01"
            if create:
                self.request("PUT", self.arm, path, {"properties": {"message": text}})
            value = self.request("GET", self.arm, path)
            if value.get("properties", {}).get("message") != text:
                raise GateError("Sentinel comment readback differs")
            return {"state": "CommentVerified", "id": comment_id}
        collection = "alerts_v2" if kind == "alert" else "incidents"
        base = "/v1.0/security/" + collection + "/" + quote(target, safe="")
        if create:
            self.request("POST", self.graph, base + "/comments",
                         {"@odata.type": "microsoft.graph.security.alertComment", "comment": text})
        value = self.request("GET", self.graph, base + "?$select=id,comments")
        if value.get("id") != target:
            raise GateError("Case identity mismatch")
        matches = [c for c in value.get("comments", []) if c.get("comment") == text]
        if len(matches) != 1:
            raise GateError("Case comment requires reconciliation")
        return {"state": "CommentVerified", "record": target}

    def step(self, state, save):
        if len(state["receipts"]) != 2 or not all(p.get("readback") is True for p in state["receipts"]):
            raise GateError("Completion requires both independent readbacks")
        if not self.enabled:
            state["state"] = "AwaitingNotificationConfiguration"
            save(state)
            return
        if self.targets and self.case_machine != state["binding"]["machineId"]:
            raise GateError("Case targets are not approved for this machine")
        context = {"mailbox": self.mailbox, "recipients": self.recipients,
                   "targets": self.targets, "caseMachine": self.case_machine}
        if state.get("completionContext", context) != context:
            raise GateError("Completion configuration changed; reconcile original targets")
        if "completionContext" not in state:
            state["completionContext"] = context
            save(state)
        if self.clock() >= state["deadline"]:
            state["state"], state["error"] = "Uncertain", "Completion deadline reached; reconcile prior effects"
            save(state)
            return
        effects = state.setdefault("completion", {})
        if "mail" not in effects:
            # Read before first POST as well, so migration cannot silently duplicate a prior submission.
            found = self.mail_readback(state)
            if found:
                effects["mail"] = found
                save(state)
                return
            effects["mail"] = {"state": "Intent", "started": self.clock()}
            save(state)
            try:
                self.send(state)
            except Exception:
                # Outcome may be accepted remotely. Persisted intent permits readback only.
                effects["mail"]["state"] = "UncertainSubmission"
            else:
                effects["mail"]["state"] = "Submitted"
            state["due"] = self.clock() + 30
            save(state)
            return
        if effects["mail"]["state"] != "SentItemsVerified":
            found = self.mail_readback(state)
            if found:
                effects["mail"] = found
            elif self.clock() - effects["mail"]["started"] > 300:
                state["state"], state["error"] = "Uncertain", "Mail outcome requires independent reconciliation"
            state["due"] = self.clock() + 30
            save(state)
            return
        for kind in sorted(self.targets):
            if effects.get(kind, {}).get("state") == "CommentVerified":
                continue
            create = kind not in effects
            if create:
                effects[kind] = {"state": "Intent"}
                save(state)
            try:
                effects[kind] = self.comment(state, kind, create)
            except Exception:
                # Never repeat a possibly accepted Graph POST. An operator must reconcile.
                state["state"], state["error"] = "Uncertain", "Case comment requires independent reconciliation"
                save(state)
                return
            save(state)
            return
        state["state"] = "Completed"
        save(state)
