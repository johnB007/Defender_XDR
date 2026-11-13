"""Azure SDK boundary. URLs and destinations come only from reviewed settings."""
import base64
import contextlib
import hashlib
import json
import os
import threading
import time
from urllib.parse import urlsplit

import requests
from azure.core.exceptions import HttpResponseError, ResourceExistsError, ResourceNotFoundError
from azure.identity import ManagedIdentityCredential
from azure.storage.blob import BlobBlock, BlobServiceClient, ContentSettings
from azure.storage.queue import QueueClient, TextBase64EncodePolicy

from oscar import ApiError, GateError, admission, identifier, initial, safe_download_url


def endpoint(value, suffix):
    p = urlsplit(value)
    if (p.scheme != "https" or p.username or p.password or p.port not in (None, 443)
            or p.query or p.fragment or p.path not in ("", "/")
            or not p.hostname or not p.hostname.endswith(suffix)
            or "." in p.hostname[:-len(suffix)]):
        raise GateError("Configured service endpoint rejected")
    return value.rstrip("/")


class Settings:
    def __init__(self):
        self.tenant = os.environ["OSCAR_TENANT_ID"]
        self.workflow_oid = os.environ["OSCAR_WORKFLOW_PRINCIPAL_ID"]
        self.cloud = os.environ["OSCAR_CLOUD"]
        profiles = {
            "AzureCloud": ("https://api.securitycenter.microsoft.com", ".blob.core.windows.net",
                           ".queue.core.windows.net"),
            "AzureUSGovernment": ("https://api-gov.securitycenter.microsoft.us", ".blob.core.usgovcloudapi.net",
                                 ".queue.core.usgovcloudapi.net"),
            "AzureUSGovernmentDoD": ("https://api-gov.securitycenter.microsoft.us", ".blob.core.usgovcloudapi.net",
                                    ".queue.core.usgovcloudapi.net"),
        }
        if self.cloud not in profiles:
            raise GateError("Cloud profile rejected")
        base, blob_suffix, queue_suffix = profiles[self.cloud]
        self.mde = os.environ["OSCAR_MDE_ENDPOINT"].rstrip("/")
        if self.mde != base:
            raise GateError("MDE endpoint differs from selected cloud profile")
        self.scope = os.environ["OSCAR_MDE_SCOPE"]
        if not self.scope.startswith("https://") or not self.scope.endswith("/.default"):
            raise GateError("Explicit reviewed MDE scope required")
        # Identity authority and storage audience must match the chosen cloud.
        self.storage_audience = os.environ["OSCAR_STORAGE_AUDIENCE"]
        expected_audience = ("https://storage.azure.com/" if self.cloud == "AzureCloud"
                             else "https://storage.azure.us/")
        if self.storage_audience != expected_audience:
            raise GateError("Storage token audience differs from selected cloud")
        self.blob = endpoint(os.environ["OSCAR_BLOB_ENDPOINT"], blob_suffix)
        self.queue = endpoint(os.environ["OSCAR_QUEUE_ENDPOINT"], queue_suffix)
        self.download_hosts = set(json.loads(os.environ["OSCAR_MDE_DOWNLOAD_HOSTS"]))
        if not self.download_hosts:
            raise GateError("Exact reviewed MDE result hosts required")
        for host in self.download_hosts:
            endpoint("https://" + host, blob_suffix)
        self.root = r"C:\ProgramData\OscarLR"
        self.machines = json.loads(os.environ["OSCAR_APPROVED_MACHINES"])
        if not self.machines:
            raise GateError("Approved machine map is empty")
        for machine, device in self.machines.items():
            admission({"jobId": "configuration", "machineId": machine, "device": device})
        self.jobs_container = "oscar-jobs"
        self.evidence_container = "oscar-evidence"
        self.queue_name = "oscar-work"

    def authorize(self, headers):
        try:
            raw = headers["x-ms-client-principal"]
            principal = json.loads(base64.b64decode(raw, validate=True))
            claims = {c["typ"]: c["val"] for c in principal["claims"]}
            oid = claims.get("http://schemas.microsoft.com/identity/claims/objectidentifier", claims.get("oid"))
            tid = claims.get("http://schemas.microsoft.com/identity/claims/tenantid", claims.get("tid"))
            if principal.get("auth_typ") != "aad" or oid != self.workflow_oid or tid != self.tenant:
                raise ValueError()
        except (KeyError, ValueError, TypeError):
            raise GateError("Authenticated workflow identity required") from None

    def bind(self, body):
        binding = admission(body)
        if self.machines.get(binding["machineId"], "").lower() != binding["device"]:
            raise GateError("Machine is outside approved scope")
        return binding


class Mde:
    def __init__(self, settings, credential):
        self.config, self.credential = settings, credential
        self.session = requests.Session()
        self.session.trust_env = False

    def request(self, method, path, body=None):
        token = self.credential.get_token(self.config.scope).token
        # requests has no automatic HTTP retries by default. Never mount a retry adapter.
        with self.session.request(
            method, self.config.mde + path, json=body,
            headers={"Authorization": "Bearer " + token},
            timeout=(15, 60), allow_redirects=False,
        ) as response:
            if response.status_code not in (200, 201):
                raise ApiError(response.status_code)
            return response.json()

    def submit(self, machine, path):
        return self.request("POST", "/api/machines/" + machine + "/runliveresponse", {
            "Comment": "Oscar approved existing evidence retrieval",
            "Commands": [{"type": "GetFile", "params": [{"key": "Path", "value": path}]}],
        })

    def action(self, action):
        return self.request("GET", "/api/machineactions/" + action)

    def download(self, action):
        url = self.request("GET", "/api/machineactions/" + action
                           + "/GetLiveResponseResultDownloadLink(index=0)")["value"]
        safe_download_url(url, self.config.download_hosts)
        # No bearer token is forwarded to the result host. Do not log the signed URL.
        return self.session.get(url, stream=True, timeout=(15, 60), allow_redirects=False)


class EvidenceBlob:
    def __init__(self, client, alive=lambda: None):
        self.client, self.alive = client, alive
        self.deadline = time.monotonic() + 6600

    def check(self):
        self.alive()
        if time.monotonic() >= self.deadline:
            raise GateError("Evidence operation deadline reached")

    def properties(self):
        try:
            p = self.client.get_blob_properties()
            return {"metadata": p.metadata, "size": p.size}
        except ResourceNotFoundError:
            return None

    def create(self, blocks, metadata):
        staged = []
        for index, block in enumerate(blocks):
            self.check()
            block_id = base64.b64encode(f"{index:08d}".encode()).decode()
            self.client.stage_block(block_id, block, length=len(block))
            staged.append(BlobBlock(block_id=block_id))
        self.check()
        # Competing publication cannot overwrite existing content.
        self.client.commit_block_list(staged, metadata=metadata, if_none_match="*",
                                      content_settings=ContentSettings(content_type="application/octet-stream"))

    def read(self):
        stream = self.client.download_blob(max_concurrency=1)
        for chunk in stream.chunks():
            self.check()
            yield chunk


class Store:
    def __init__(self, config):
        self.config = config
        self.credential = ManagedIdentityCredential()
        self.blobs = BlobServiceClient(config.blob, credential=self.credential,
                                       audience=config.storage_audience, retry_total=0,
                                       connection_timeout=15, read_timeout=60)
        self.queue = QueueClient(config.queue, config.queue_name, credential=self.credential,
                                 audience=config.storage_audience,
                                 message_encode_policy=TextBase64EncodePolicy(), retry_total=0,
                                 connection_timeout=15, read_timeout=60)

    def close(self):
        self.queue.close()
        self.blobs.close()
        self.credential.close()

    def require_private(self):
        for name in (self.config.jobs_container, self.config.evidence_container):
            props = self.blobs.get_container_client(name).get_container_properties()
            if props.public_access is not None:
                raise GateError("Private container required")

    @staticmethod
    def key(job):
        identifier(job, r"[A-Za-z0-9][A-Za-z0-9_-]{0,63}")
        return hashlib.sha256(job.encode()).hexdigest()

    def client(self, key):
        identifier(key, r"[a-f0-9]{64}")
        return self.blobs.get_blob_client(self.config.jobs_container, key + ".json")

    def enqueue(self, key):
        self.queue.send_message(key)

    def admit(self, binding):
        key = self.key(binding["jobId"])
        client = self.client(key)
        try:
            client.upload_blob(json.dumps(initial(binding, time.time())), overwrite=False,
                               content_settings=ContentSettings(content_type="application/json"))
        except ResourceExistsError:
            existing = json.loads(client.download_blob().readall())
            if existing["binding"] != binding:
                raise GateError("Job identity is already pinned differently") from None
        # A failed queue send is recoverable by the timer or identical HTTP replay.
        self.enqueue(key)
        return key

    def read(self, key):
        return json.loads(self.client(key).download_blob().readall())

    @contextlib.contextmanager
    def locked(self, key):
        client = self.client(key)
        lease = client.acquire_lease(lease_duration=60)
        lost = threading.Event()
        stop = threading.Event()
        def renew():
            while not stop.wait(20):
                try:
                    lease.renew()
                except Exception:
                    lost.set()
                    return
        thread = threading.Thread(target=renew, daemon=True)
        thread.start()
        def alive():
            if lost.is_set():
                raise GateError("Job lease lost")
        def save(value):
            alive()
            client.upload_blob(json.dumps(value), overwrite=True, lease=lease)
        try:
            yield self.read(key), save, alive
        finally:
            stop.set()
            thread.join(timeout=25)
            try:
                lease.release()
            except HttpResponseError:
                pass

    def evidence(self, binding, part, alive):
        name = self.key(binding["jobId"]) + "/" + part["name"]
        return EvidenceBlob(self.blobs.get_blob_client(self.config.evidence_container, name), alive)

    def due(self):
        container = self.blobs.get_container_client(self.config.jobs_container)
        for blob in container.list_blobs():
            key = blob.name.removesuffix(".json")
            state = self.read(key)
            if state["state"] not in {"Verified", "Failed", "Uncertain"} and state["due"] <= time.time():
                yield key
