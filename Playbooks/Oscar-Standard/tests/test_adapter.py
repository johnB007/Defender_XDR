import base64
import copy
import json
import os
from pathlib import Path
import sys
import unittest
from unittest.mock import MagicMock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "function"))
import azure.functions as func
from azure.core.exceptions import ResourceExistsError, ResourceNotFoundError
import azure_adapter
from azure_adapter import EvidenceBlob, Mde, Settings, Store, endpoint
import function_app
from oscar import ApiError, GateError, initial
from test_oscar import ACTION, BINDING, NOW, part


ENV = {
    "OSCAR_TENANT_ID": "00000000-0000-0000-0000-000000000000",
    "OSCAR_WORKFLOW_PRINCIPAL_ID": "11111111-1111-1111-1111-111111111111",
    "OSCAR_CLOUD": "AzureCloud",
    "OSCAR_MDE_ENDPOINT": "https://api.securitycenter.microsoft.com",
    "OSCAR_MDE_SCOPE": "https://api.securitycenter.microsoft.com/.default",
    "OSCAR_STORAGE_AUDIENCE": "https://storage.azure.com/",
    "OSCAR_BLOB_ENDPOINT": "https://synthetic.blob.core.windows.net",
    "OSCAR_QUEUE_ENDPOINT": "https://synthetic.queue.core.windows.net",
    "OSCAR_MDE_DOWNLOAD_HOSTS": '["result.blob.core.windows.net"]',
    "OSCAR_APPROVED_MACHINES": json.dumps({BINDING["machineId"]: BINDING["device"]}),
}


def headers(oid=None, tid=None, auth="aad"):
    value = {"auth_typ": auth, "claims": [
        {"typ": "oid", "val": oid or ENV["OSCAR_WORKFLOW_PRINCIPAL_ID"]},
        {"typ": "tid", "val": tid or ENV["OSCAR_TENANT_ID"]},
    ]}
    return {"x-ms-client-principal": base64.b64encode(json.dumps(value).encode()).decode()}


class SettingsTests(unittest.TestCase):
    def setUp(self):
        self.patch = patch.dict(os.environ, ENV)
        self.patch.start()
        self.addCleanup(self.patch.stop)
        self.settings = Settings()

    def test_allowed_and_denied_identity(self):
        self.settings.authorize(headers())
        for value in ({}, {"x-ms-client-principal": "bad!"},
                      headers(oid="different"), headers(tid="different"), headers(auth="other")):
            with self.assertRaises(GateError):
                self.settings.authorize(value)

    def test_machine_scope_and_extra_payload(self):
        self.assertEqual(self.settings.bind(BINDING), BINDING)
        for binding in ({**BINDING, "machineId": "b" * 40},
                        {**BINDING, "device": "different"}, {**BINDING, "url": "https://evil.example"}):
            with self.assertRaises(GateError):
                self.settings.bind(binding)

    def test_configured_endpoint_rejection(self):
        for url in ("http://synthetic.blob.core.windows.net",
                    "https://synthetic.blob.core.windows.net/extra",
                    "https://synthetic.blob.core.windows.net?secret=x",
                    "https://nested.synthetic.blob.core.windows.net",
                    "https://user@synthetic.blob.core.windows.net",
                    "https://synthetic.blob.core.windows.net.evil.example"):
            with self.assertRaises(GateError):
                endpoint(url, ".blob.core.windows.net")

    def test_cloud_endpoint_mismatch(self):
        for override in (
            {"OSCAR_CLOUD": "Other"},
            {"OSCAR_MDE_ENDPOINT": "https://evil.example"},
            {"OSCAR_STORAGE_AUDIENCE": "https://storage.azure.us/"},
            {"OSCAR_MDE_DOWNLOAD_HOSTS": "[]"},
        ):
            with patch.dict(os.environ, override), self.assertRaises(GateError):
                Settings()


class AdapterTests(unittest.TestCase):
    def setUp(self):
        with patch.dict(os.environ, ENV):
            self.settings = Settings()

    def test_mde_post_has_no_http_retry_and_closes_response(self):
        credential = MagicMock()
        credential.get_token.return_value.token = "synthetic"
        api = Mde(self.settings, credential)
        self.addCleanup(api.session.close)
        self.assertFalse(api.session.trust_env)
        self.assertEqual(api.session.get_adapter(self.settings.mde).max_retries.total, 0)
        response = MagicMock(status_code=429)
        response.__enter__.return_value = response
        with patch.object(api.session, "request", return_value=response) as request:
            with self.assertRaises(ApiError):
                api.submit(BINDING["machineId"], r"C:\ProgramData\OscarLR\synthetic_job\status.json")
            self.assertEqual(request.call_count, 1)
            self.assertFalse(request.call_args.kwargs["allow_redirects"])
            response.__exit__.assert_called_once()

    def test_download_url_is_not_an_authorized_api_call(self):
        api = Mde(self.settings, MagicMock())
        self.addCleanup(api.session.close)
        with patch.object(api, "request", return_value={
            "value": "https://result.blob.core.windows.net/file?sig=synthetic"
        }) as request, patch.object(api.session, "get") as get:
            api.download(ACTION)
            self.assertIn("GetLiveResponseResultDownloadLink(index=0)", request.call_args.args[1])
            self.assertNotIn("headers", get.call_args.kwargs)
            self.assertTrue(get.call_args.kwargs["stream"])
            self.assertFalse(get.call_args.kwargs["allow_redirects"])
        with patch.object(api, "request", return_value={"value": "https://169.254.169.254/"}), \
                patch.object(api.session, "get") as get:
            with self.assertRaises(GateError):
                api.download(ACTION)
            get.assert_not_called()

    def test_block_commit_waits_for_eof_and_uses_create_only(self):
        client = MagicMock()
        blob = EvidenceBlob(client)
        def broken():
            yield b"partial"
            raise GateError("Digest mismatch at EOF")
        with self.assertRaises(GateError):
            blob.create(broken(), {"hold": "true"})
        client.stage_block.assert_called_once()
        client.commit_block_list.assert_not_called()
        blob.create(iter([b"one", b"two"]), {"hold": "true"})
        self.assertEqual(client.commit_block_list.call_args.kwargs["if_none_match"], "*")

    def test_evidence_property_conflict_is_not_missing(self):
        client = MagicMock()
        client.get_blob_properties.side_effect = PermissionError()
        with self.assertRaises(PermissionError):
            EvidenceBlob(client).properties()
        client.get_blob_properties.side_effect = ResourceNotFoundError()
        self.assertIsNone(EvidenceBlob(client).properties())

    def test_public_container_stops_before_retrieval(self):
        store = Store.__new__(Store)
        store.config = self.settings
        store.blobs = MagicMock()
        props = store.blobs.get_container_client.return_value.get_container_properties.return_value
        props.public_access = None
        store.require_private()
        props.public_access = "blob"
        with self.assertRaises(GateError):
            store.require_private()

    def test_store_admission_replay_and_machine_binding(self):
        store = Store.__new__(Store)
        store.config = self.settings
        client = MagicMock()
        store.client, store.enqueue = MagicMock(return_value=client), MagicMock()
        self.assertEqual(store.admit(BINDING), Store.key(BINDING["jobId"]))
        client.upload_blob.assert_called_once()
        client.upload_blob.side_effect = ResourceExistsError()
        state = initial(BINDING, NOW)
        client.download_blob.return_value.readall.return_value = json.dumps(state)
        store.admit(BINDING)
        state["binding"] = {**BINDING, "machineId": "b" * 40}
        client.download_blob.return_value.readall.return_value = json.dumps(state)
        with self.assertRaises(GateError):
            store.admit(BINDING)
        self.assertEqual(store.enqueue.call_count, 2)

    def test_renewable_lease_releases_on_worker_error(self):
        store = Store.__new__(Store)
        client = MagicMock()
        store.client, store.read = MagicMock(return_value=client), MagicMock(return_value={})
        with self.assertRaises(ValueError):
            with store.locked("a" * 64) as (state, save, alive):
                save({"hold": True})
                self.assertIsNotNone(client.upload_blob.call_args.kwargs["lease"])
                raise ValueError()
        client.acquire_lease.assert_called_once_with(lease_duration=60)
        client.acquire_lease.return_value.release.assert_called_once()

    def test_sdk_clients_initialize_without_network(self):
        # Client construction does not acquire tokens or call Azure.
        store = Store(self.settings)
        self.assertEqual(store.queue.queue_name, "oscar-work")
        self.assertEqual(store.blobs.account_name, "synthetic")
        store.queue.close()
        store.blobs.close()
        store.credential.close()


class FunctionTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.handlers = {f.get_function_name(): f.get_user_function()
                        for f in function_app.app.get_functions()}

    def setUp(self):
        with patch.dict(os.environ, ENV):
            self.settings = Settings()
        self.store = MagicMock()
        self.key = "a" * 64
        self.store.admit.return_value = self.key
        self.services = patch.object(function_app, "services", return_value=(self.settings, self.store))
        self.services.start()
        self.addCleanup(self.services.stop)

    def request(self, method="POST", body=None, hdr=None):
        return func.HttpRequest(method, "https://synthetic.example/api/jobs",
                                headers=hdr if hdr is not None else headers(),
                                route_params={"key": self.key},
                                body=json.dumps(body or BINDING).encode())

    def test_async_submit_returns_202_without_download(self):
        response = self.handlers["submit"](self.request())
        self.assertEqual(response.status_code, 202)
        self.assertEqual(json.loads(response.get_body())["jobKey"], self.key)
        self.store.admit.assert_called_once_with(BINDING)
        self.store.evidence.assert_not_called()

    def test_unsigned_submission_denied_before_state_write(self):
        response = self.handlers["submit"](self.request(hdr={}))
        self.assertEqual(response.status_code, 403)
        self.store.admit.assert_not_called()

    def test_oversized_and_unapproved_requests_do_not_enqueue(self):
        for body in ({**BINDING, "device": "other"}, {**BINDING, "extra": "x" * 5000}):
            response = self.handlers["submit"](self.request(body=body))
            self.assertEqual(response.status_code, 403)
        self.store.admit.assert_not_called()

    def test_status_returns_only_safe_receipts(self):
        self.store.read.return_value = {**initial(BINDING, NOW),
                                       "private": "do not return", "effect": {"url": "do not return"}}
        response = self.handlers["status"](self.request(method="GET"))
        body = json.loads(response.get_body())
        self.assertNotIn("effect", body)
        self.assertNotIn("binding", body)
        self.assertNotIn("private", body)

    def test_read_retry_does_not_repeat_post(self):
        state = initial(BINDING, NOW)
        state["effect"] = {"state": "Accepted", "id": ACTION}
        saved = []
        from contextlib import contextmanager
        @contextmanager
        def locked(key):
            yield state, lambda value: saved.append(copy.deepcopy(value)), lambda: None
        self.store.locked = locked
        message = MagicMock()
        message.get_body.return_value = self.key.encode()
        with patch.object(function_app, "Engine") as engine, patch.object(function_app, "Mde") as mde:
            engine.return_value.step.side_effect = ApiError(429)
            self.handlers["worker"](message)
            mde.return_value.submit.assert_not_called()
            self.assertEqual(state["readRetries"], 1)
            self.assertEqual(state["state"], "Monitoring")
            state["readRetries"] = 8
            self.handlers["worker"](message)
            self.assertEqual(state["state"], "Uncertain")
            self.assertEqual(state["effect"]["id"], ACTION)

    def test_terminal_duplicate_cannot_change_completed_state(self):
        state = {**initial(BINDING, NOW), "state": "Completed"}
        from contextlib import contextmanager
        @contextmanager
        def locked(key):
            yield state, MagicMock(), MagicMock()
        self.store.locked = locked
        message = MagicMock()
        message.get_body.return_value = self.key.encode()
        self.handlers["worker"](message)
        self.store.require_private.assert_not_called()
        self.assertEqual(state["state"], "Completed")
        self.store.close.assert_called_once()

    def test_verified_job_runs_completion_without_another_retrieval(self):
        state = {**initial(BINDING, NOW), "state": "Verified"}
        from contextlib import contextmanager
        @contextmanager
        def locked(key):
            yield state, MagicMock(), MagicMock()
        self.store.locked = locked
        message = MagicMock()
        message.get_body.return_value = self.key.encode()
        with patch.object(function_app, "Engine") as engine, \
                patch.object(function_app, "Completion") as completion:
            self.handlers["worker"](message)
            engine.assert_not_called()
            completion.return_value.step.assert_called_once()
            completion.return_value.close.assert_called_once()


if __name__ == "__main__":
    unittest.main()
