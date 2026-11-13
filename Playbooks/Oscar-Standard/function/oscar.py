"""Oscar retrieval core. No collector dispatch, endpoint upload or deletion."""
import gzip
import hashlib
import html
import json
import ntpath
import re
import time
from urllib.parse import urlsplit


class GateError(Exception):
    pass


class ApiError(Exception):
    def __init__(self, status):
        self.status = status


TERMINAL = {"Completed", "Failed", "Uncertain", "AwaitingNotificationConfiguration"}
MAX_PART = 2147483648
CHUNK = 1024 * 1024


def identifier(value, pattern):
    if not isinstance(value, str) or not re.fullmatch(pattern, value):
        raise GateError("Invalid identifier")
    return value


def admission(value):
    if not isinstance(value, dict) or set(value) != {"jobId", "machineId", "device"}:
        raise GateError("Only jobId, machineId and device are accepted")
    return {
        "jobId": identifier(value["jobId"], r"[A-Za-z0-9][A-Za-z0-9_-]{0,63}"),
        "machineId": identifier(value["machineId"], r"[a-f0-9]{40}"),
        "device": identifier(value["device"], r"[A-Za-z0-9][A-Za-z0-9.-]{0,252}").lower(),
    }


def manifest(value, binding, root):
    if not isinstance(value, dict) or (
        value.get("jobId") != binding["jobId"]
        or str(value.get("device", "")).lower() != binding["device"]
        or value.get("mode") != "Real"
        or value.get("collectionState") != "Collected"
        or type(value.get("exitCode")) is not int or value["exitCode"] != 0
        or value.get("lrRetrievalEligible") is not True
        or value.get("failureCode")
    ):
        raise GateError("Completion identity or state rejected")
    parts = value.get("artifacts")
    if not isinstance(parts, list) or len(parts) != 2:
        raise GateError("Exactly two original archive parts required")
    names = set()
    result = []
    for index, part in enumerate(parts, 1):
        name = identifier(part.get("name"), r"[A-Za-z0-9_][A-Za-z0-9_.-]*\.7z\.00[12]")
        if not name.endswith(f".00{index}") or name in names:
            raise GateError("Archive sequence rejected")
        names.add(name)
        length = part.get("lengthBytes")
        digest = identifier(part.get("sha256"), r"[A-Fa-f0-9]{64}").lower()
        path = ntpath.join(root, binding["jobId"], "collected", name)
        if type(length) is not int or not 0 < length <= MAX_PART or part.get("localPath") != path:
            raise GateError("Archive length or approved path rejected")
        result.append({"name": name, "lengthBytes": length, "sha256": digest, "localPath": path})
    bases = [p["name"][:-3] for p in result]
    if bases[0] != bases[1]:
        # Oscar embeds a different vendor token in each archive part name.
        identities = [re.fullmatch(r"(irrtOscarUpload_.+_\d+_)[A-F0-9]{40}\.7z\.", base)
                      for base in bases]
        if not all(identities) or identities[0][1] != identities[1][1]:
            raise GateError("Archive names differ")
    return result


def safe_download_url(url, hosts):
    parsed = urlsplit(url)
    if (parsed.scheme != "https" or parsed.username or parsed.password
            or parsed.port not in (None, 443) or parsed.fragment
            or parsed.hostname not in hosts):
        raise GateError("Download host rejected")
    return url


class PrefixReader:
    def __init__(self, raw):
        self.raw = raw
        self.prefix = raw.read(2)

    def read(self, size=-1):
        prefix = self.prefix if size < 0 else self.prefix[:size]
        self.prefix = self.prefix[len(prefix):]
        remaining = -1 if size < 0 else size - len(prefix)
        return prefix + (self.raw.read(remaining) if remaining else b"")


class TransportReader:
    def __init__(self, raw, maximum, deadline, clock):
        self.raw, self.maximum, self.deadline, self.clock = raw, maximum, deadline, clock
        self.count = 0

    def read(self, size=-1):
        if self.clock() >= self.deadline:
            raise GateError("Transport deadline exceeded")
        # A GZip filename or comment can otherwise consume unbounded input.
        size = min(size if size >= 0 else CHUNK, self.maximum - self.count + 1)
        block = self.raw.read(size)
        self.count += len(block)
        if self.count > self.maximum:
            raise GateError("Transport envelope exceeds bound")
        return block


def stream_blocks(response, maximum, clock=time.monotonic, seconds=5400):
    """Decode only the MDE GZip transport envelope, never archive encryption."""
    deadline = clock() + seconds
    with response:
        if response.status_code != 200:
            raise GateError("Evidence download failed")
        # Decode an HTTP content encoding first. Then inspect MDE file transport.
        response.raw.decode_content = True
        source = PrefixReader(TransportReader(response.raw, 2 * maximum + CHUNK, deadline, clock))
        decoded = gzip.GzipFile(fileobj=source) if source.prefix == b"\x1f\x8b" else source
        total = 0
        try:
            while True:
                if clock() >= deadline:
                    raise GateError("Transfer deadline exceeded")
                block = decoded.read(CHUNK)
                if not block:
                    break
                total += len(block)
                if total > maximum:
                    raise GateError("Decoded length exceeds bound")
                yield block
        except (OSError, EOFError) as error:
            raise GateError("Invalid transport envelope") from error
        finally:
            if decoded is not source:
                decoded.close()


def hash_blocks(blocks, maximum):
    size, digest = 0, hashlib.sha256()
    for block in blocks:
        size += len(block)
        if size > maximum:
            raise GateError("Readback exceeds expected length")
        digest.update(block)
    return size, digest.hexdigest()


def transfer(response, blob, part, binding, seconds=5400):
    try:
        return _transfer(response, blob, part, binding, seconds)
    finally:
        response.close()


def _transfer(response, blob, part, binding, seconds):
    metadata = {
        "job": binding["jobId"], "machine": binding["machineId"],
        "sha256": part["sha256"], "length": str(part["lengthBytes"]),
        "hold": "true",
    }
    existing = blob.properties()
    if existing is not None:
        response.close()
        if existing["metadata"] != metadata or existing["size"] != part["lengthBytes"]:
            raise GateError("Existing evidence conflicts. No overwrite permitted")
    else:
        count, digest = 0, hashlib.sha256()
        def blocks():
            nonlocal count
            for block in stream_blocks(response, part["lengthBytes"], seconds=seconds):
                count += len(block)
                digest.update(block)
                yield block
            if count != part["lengthBytes"] or digest.hexdigest() != part["sha256"]:
                raise GateError("Original length or hash mismatch")
        # Upload stages blocks and commits only after the generator validates EOF.
        blob.create(blocks(), metadata)
    # Independent full Blob GET, including on an idempotent resume.
    size, digest = hash_blocks(blob.read(), part["lengthBytes"])
    if (size, digest) != (part["lengthBytes"], part["sha256"]):
        raise GateError("Independent Blob readback mismatch")
    return {"name": part["name"], "lengthBytes": size, "sha256": digest, "readback": True}


def notification_preview(binding, receipts):
    if len(receipts) != 2 or not all(p.get("readback") is True for p in receipts):
        raise GateError("Notification requires both readbacks")
    job = html.escape(binding["jobId"])
    device = html.escape(binding["device"])
    summary = f'{len(receipts)} archive parts. {sum(p["lengthBytes"] for p in receipts) / (1024 ** 3):.2f} GiB total.'
    rows = "".join(
        '<tr><td style="padding:16px;border:1px solid #dfe3e8"><b>'
        + html.escape(p["name"]) + "</b><p>" + str(p["lengthBytes"])
        + ' bytes</p><p style="font:11px Consolas,monospace;word-break:break-all">'
        + html.escape(p["sha256"]) + "</p></td></tr>" for p in receipts
    )
    return (
        "<!doctype html><html><head><meta charset=\"utf-8\"><title>Oscar retrieval</title>"
        '</head><body style="font-family:Segoe UI,Arial,sans-serif">'
        '<table width="640" style="width:100%;max-width:640px;border-collapse:collapse">'
        '<tr><td style="background:#7f1d1d;color:white;padding:20px">'
        "<h1>Oscar retrieval preview</h1></td></tr>"
        '<tr><td style="background:#111827;color:white;padding:14px">'
        + device + ". Run " + job + ".<br>" + summary + "</td></tr>" + rows
        + '<tr><td style="padding:16px"><p>Both original parts passed full readback. '
        "Archive opening and email delivery are not verified.</p>"
        "<p>No download links are issued. Keep both parts together. Never run evidence files. "
        "Evidence hold remains active. No deletion is scheduled.</p></td></tr></table></body></html>"
    )


class Engine:
    """One bounded transition per queue invocation. State writes precede POST."""
    def __init__(self, api, evidence, root, clock=time.time):
        self.api, self.evidence, self.root, self.clock = api, evidence, root, clock

    def step(self, state, save):
        if state["state"] in TERMINAL or state["state"] == "Verified":
            return
        now = self.clock()
        if now >= state["deadline"]:
            state["state"], state["error"] = "Uncertain", "Job deadline reached; preserve evidence"
            save(state)
            return
        if now < state.get("due", 0):
            return
        effect = state.get("effect")
        if effect is None:
            stage = state["stage"]
            path = (ntpath.join(self.root, state["binding"]["jobId"], "status.json")
                    if stage == "manifest" else state["parts"][stage]["localPath"])
            state["effect"] = {"state": "Intent", "path": path, "started": now}
            save(state)
            try:
                action = self.api.submit(state["binding"]["machineId"], path)
                action_id = identifier(action.get("id"), r"[a-fA-F0-9-]{36}")
                if action.get("machineId") != state["binding"]["machineId"]:
                    raise GateError("Submitted action machine mismatch")
                state["effect"].update(state="Accepted", id=action_id, accepted=now)
                save(state)
            except Exception:
                # Even a timeout can follow acceptance by MDE. Never repeat POST.
                state["state"], state["error"] = "Uncertain", "GetFile outcome requires reconciliation"
                save(state)
            return
        if effect["state"] != "Accepted":
            state["state"], state["error"] = "Uncertain", "Unresolved durable intent"
            save(state)
            return
        try:
            action = self.api.action(effect["id"])
        except ApiError as error:
            if error.status == 404 and now - effect["accepted"] < 120:
                state["due"] = now + 15
                save(state)
                return
            raise
        if (action.get("id") != effect["id"]
                or action.get("machineId") != state["binding"]["machineId"]
                or action.get("type") != "LiveResponse"):
            raise GateError("Action identity mismatch")
        if action.get("status") in {"Pending", "InProgress"}:
            if now - effect["accepted"] > 7200:
                raise GateError("Action polling deadline reached")
            state["due"] = now + 15
            save(state)
            return
        commands = action.get("commands", [])
        if (action.get("status") != "Succeeded" or len(commands) != 1
                or commands[0].get("commandStatus") != "Completed" or commands[0].get("errors")
                or commands[0].get("command") != {
                    "type": "GetFile", "params": [{"key": "Path", "value": effect["path"]}]}):
            raise GateError("GetFile command failed or differs from pinned path")
        response = self.api.download(effect["id"])
        if state["stage"] == "manifest":
            raw = b"".join(stream_blocks(response, 131072, seconds=min(120, state["deadline"] - self.clock())))
            value = json.loads(raw.decode("utf-8-sig"))
            binding = state["binding"]
            if (value.get("jobId") != binding["jobId"]
                    or str(value.get("device", "")).lower() != binding["device"]
                    or value.get("mode") != "Real"):
                raise GateError("Monitoring identity rejected")
            if value.get("collectionState") in {"Failed", "TimedOut", "Cancelled", "Partial"} or value.get("failureCode"):
                raise GateError("Collection terminal failure; preserve partial evidence")
            if value.get("collectionState") != "Collected":
                if value.get("collectionState") not in {"Requested", "Running"}:
                    raise GateError("Unknown collection state")
                state["effect"], state["due"] = None, now + 60
                save(state)
                return
            state["parts"] = manifest(value, binding, self.root)
            state["stage"], state["effect"], state["due"] = 0, None, now
        else:
            part = state["parts"][state["stage"]]
            try:
                destination = self.evidence(state["binding"], part)
            except Exception:
                response.close()
                raise
            receipt = transfer(response, destination, part, state["binding"],
                               seconds=min(5400, state["deadline"] - self.clock()))
            state["receipts"].append(receipt)
            state["stage"] += 1
            state["effect"], state["due"] = None, now
            if state["stage"] == 2:
                state["state"] = "Verified"
                state["verifiedAt"] = now
        save(state)


def initial(binding, now):
    return {"binding": binding, "state": "Monitoring", "stage": "manifest",
            "effect": None, "receipts": [], "hold": True, "created": now,
            "deadline": now + 21600, "due": now}
