import copy
import gzip
import hashlib
import io
import json
import ntpath
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "function"))
from oscar import (
    ApiError, CHUNK, Engine, GateError, MAX_PART, admission, hash_blocks,
    initial, manifest, notification_preview, safe_download_url, stream_blocks, transfer,
)

ROOT = r"C:\ProgramData\OscarLR"
BINDING = {"jobId": "synthetic_job", "machineId": "a" * 40, "device": "synthetic.example"}
ACTION = "11111111-1111-1111-1111-111111111111"
NOW = 1000


def part(data=b"original encrypted archive bytes", sequence=1):
    name = f"synthetic.7z.00{sequence}"
    return {"name": name, "lengthBytes": len(data), "sha256": hashlib.sha256(data).hexdigest(),
            "localPath": ntpath.join(ROOT, BINDING["jobId"], "collected", name)}


def ready():
    return {**BINDING, "mode": "Real", "collectionState": "Collected", "exitCode": 0,
            "lrRetrievalEligible": True, "artifacts": [part(), part(sequence=2)]}


class Response:
    def __init__(self, value, status=200):
        self.raw = io.BytesIO(value)
        self.status_code, self.closed = status, False

    def __enter__(self):
        return self

    def __exit__(self, *args):
        self.close()

    def close(self):
        self.closed = True
        self.raw.close()


class Blob:
    def __init__(self):
        self.data, self.metadata, self.creates, self.reads = None, None, 0, 0
        self.corrupt = False

    def properties(self):
        return None if self.data is None else {"metadata": self.metadata, "size": len(self.data)}

    def create(self, blocks, metadata):
        self.creates += 1
        data = b"".join(blocks)
        self.data, self.metadata = data, metadata

    def read(self):
        self.reads += 1
        yield b"corrupted" if self.corrupt else self.data


class Api:
    def __init__(self, payload=None):
        self.posts, self.gets = [], []
        self.payload = payload or json.dumps(ready()).encode()
        self.error, self.post_error = None, False
        self.last_path = None
        self.override = {}

    def submit(self, machine, path):
        self.posts.append((machine, path))
        self.last_path = path
        if self.post_error:
            raise TimeoutError()
        return {"id": ACTION, "machineId": machine}

    def action(self, action):
        self.gets.append(action)
        if self.error:
            raise ApiError(self.error)
        return {
            "id": ACTION, "machineId": BINDING["machineId"], "type": "LiveResponse",
            "status": "Succeeded",
            "commands": [{"commandStatus": "Completed", "errors": [],
                          "command": {"type": "GetFile", "params": [
                              {"key": "Path", "value": self.last_path}]} }],
            **self.override,
        }

    def download(self, action):
        return Response(gzip.compress(self.payload))


class TransferTests(unittest.TestCase):
    def test_exact_2_gib_stream_with_independent_readback(self):
        block = b"x" * CHUNK
        expected = hashlib.sha256()
        for _ in range(MAX_PART // CHUNK):
            expected.update(block)
        p = part()
        p.update(lengthBytes=MAX_PART, sha256=expected.hexdigest())
        class Raw:
            remaining = MAX_PART
            def read(self, size):
                length = min(size, self.remaining)
                self.remaining -= length
                return block[:length]
            def close(self):
                pass
        class StreamingBlob:
            committed = False
            def properties(self):
                return None
            def create(self, blocks, metadata):
                size, digest = hash_blocks(blocks, MAX_PART)
                self.assertion = (size, digest)
                self.committed = True
            def read(self):
                for _ in range(MAX_PART // CHUNK):
                    yield block
        response, blob = Response(b""), StreamingBlob()
        response.raw = Raw()
        receipt = transfer(response, blob, p, BINDING)
        self.assertTrue(blob.committed)
        self.assertEqual(blob.assertion, (MAX_PART, p["sha256"]))
        self.assertEqual(receipt["lengthBytes"], MAX_PART)
        self.assertTrue(response.closed)

    def test_raw_and_gzip_boundary_bytes(self):
        for data in (b"x", b"\x1f", b"x" * (CHUNK + 1), b"7z\xbc\xaf" + bytes(range(256)) * 30):
            for encoded in (data, gzip.compress(data)):
                response, blob = Response(encoded), Blob()
                receipt = transfer(response, blob, part(data), BINDING)
                self.assertEqual(blob.data, data)
                self.assertEqual(blob.reads, 1)
                self.assertTrue(response.closed)
                self.assertTrue(receipt["readback"])

    def test_http_content_encoding_then_mde_envelope(self):
        from urllib3.response import HTTPResponse
        data = b"original encrypted archive bytes"
        for encoded in (data, gzip.compress(data)):
            response = Response(b"")
            response.raw = HTTPResponse(body=io.BytesIO(gzip.compress(encoded)),
                                        headers={"Content-Encoding": "gzip"},
                                        preload_content=False, decode_content=False)
            blob = Blob()
            transfer(response, blob, part(data), BINDING)
            self.assertEqual(blob.data, data)
            self.assertTrue(response.closed)

    def test_gzip_bomb_is_bounded_and_closed(self):
        response = Response(gzip.compress(b"x" * (CHUNK + 1)))
        with self.assertRaises(GateError):
            list(stream_blocks(response, 100))
        self.assertTrue(response.closed)

    def test_truncated_gzip_closed(self):
        response = Response(gzip.compress(b"content")[:-4])
        with self.assertRaises(GateError):
            list(stream_blocks(response, 100))
        self.assertTrue(response.closed)

    def test_bad_gzip_crc_closed(self):
        raw = bytearray(gzip.compress(b"content"))
        raw[-8] ^= 0xFF
        response = Response(bytes(raw))
        with self.assertRaises(GateError):
            list(stream_blocks(response, 100))
        self.assertTrue(response.closed)

    def test_http_failure_closed(self):
        response = Response(b"secret response", 302)
        with self.assertRaises(GateError):
            list(stream_blocks(response, 10))
        self.assertTrue(response.closed)

    def test_length_and_hash_failure_never_commits(self):
        for data in (b"too short", b"x" * 100):
            response, blob = Response(data), Blob()
            with self.assertRaises(GateError):
                transfer(response, blob, part(), BINDING)
            self.assertTrue(response.closed)
            self.assertIsNone(blob.data)
        response, blob = Response(b"X" * part()["lengthBytes"]), Blob()
        with self.assertRaises(GateError):
            transfer(response, blob, part(), BINDING)
        self.assertIsNone(blob.data)
        self.assertTrue(response.closed)

    def test_stage_failure_closes_response(self):
        class Failing(Blob):
            def create(self, blocks, metadata):
                next(blocks)
                raise OSError("Storage interrupted")
        response = Response(b"x" * (CHUNK + 10))
        with self.assertRaises(OSError):
            transfer(response, Failing(), part(b"x" * (CHUNK + 10)), BINDING)
        self.assertTrue(response.closed)

    def test_readback_corruption_is_not_success(self):
        blob, response = Blob(), Response(b"bytes")
        blob.corrupt = True
        with self.assertRaises(GateError):
            transfer(response, blob, part(b"bytes"), BINDING)
        self.assertTrue(response.closed)
        self.assertIsNotNone(blob.data)

    def test_existing_matching_blob_requires_full_readback(self):
        blob = Blob()
        for _ in range(2):
            transfer(Response(b"content"), blob, part(b"content"), BINDING)
        self.assertEqual(blob.creates, 1)
        self.assertEqual(blob.reads, 2)

    def test_conflicting_blob_is_never_overwritten(self):
        blob = Blob()
        transfer(Response(b"content"), blob, part(b"content"), BINDING)
        blob.metadata["machine"] = "b" * 40
        response = Response(b"content")
        with self.assertRaises(GateError):
            transfer(response, blob, part(b"content"), BINDING)
        self.assertTrue(response.closed)
        self.assertEqual(blob.creates, 1)

    def test_deadline_closes_response(self):
        ticks = iter([0, 2])
        response = Response(b"content")
        with self.assertRaises(GateError):
            list(stream_blocks(response, 100, clock=lambda: next(ticks), seconds=1))
        self.assertTrue(response.closed)

    def test_independent_readback_limit(self):
        with self.assertRaises(GateError):
            hash_blocks([b"too much"], 1)


class AdmissionTests(unittest.TestCase):
    def test_binding_and_extra_fields(self):
        self.assertEqual(admission(BINDING), BINDING)
        self.assertEqual(admission({**BINDING, "device": "synthetic-host"})["device"], "synthetic-host")
        for key in ("url", "root", "destination", "callback", "dispatch", "sas"):
            with self.assertRaises(GateError):
                admission({**BINDING, key: "not accepted"})

    def test_identifier_path_injection(self):
        for value in ("..", r"a\b", "a/b", "a?url", "a%2fb", "", "a" * 65):
            with self.assertRaises(GateError):
                admission({**BINDING, "jobId": value})

    def test_manifest_identity_and_original_parts(self):
        self.assertEqual(len(manifest(ready(), BINDING, ROOT)), 2)
        for key, value in (("jobId", "other"), ("device", "other"), ("mode", "Mock"),
                           ("exitCode", False), ("lrRetrievalEligible", False),
                           ("collectionState", "Partial")):
            fixture = ready()
            fixture[key] = value
            with self.assertRaises(GateError):
                manifest(fixture, BINDING, ROOT)

    def test_manifest_size_and_sequence(self):
        for mutation in ("size", "path", "sequence", "hash", "names", "count"):
            fixture = ready()
            if mutation == "size":
                fixture["artifacts"][0]["lengthBytes"] = MAX_PART + 1
            elif mutation == "path":
                fixture["artifacts"][0]["localPath"] = r"C:\other"
            elif mutation == "sequence":
                fixture["artifacts"].reverse()
            elif mutation == "hash":
                fixture["artifacts"][0]["sha256"] = "invalid"
            elif mutation == "names":
                fixture["artifacts"][1] = part(sequence=1)
            else:
                fixture["artifacts"].pop()
            with self.assertRaises(GateError):
                manifest(fixture, BINDING, ROOT)

    def test_exact_ssrf_host_allowlist(self):
        approved = {"result.blob.core.windows.net"}
        self.assertTrue(safe_download_url("https://result.blob.core.windows.net/file?sig=synthetic", approved))
        for url in (
            "http://result.blob.core.windows.net/file",
            "https://result.blob.core.windows.net.evil.example/file",
            "https://evil.blob.core.windows.net/file",
            "https://user:pass@result.blob.core.windows.net/file",
            "https://127.0.0.1/file", "https://169.254.169.254/file",
            "https://result.blob.core.windows.net:444/file",
            "https://result.blob.core.windows.net/file#fragment",
        ):
            with self.assertRaises(GateError):
                safe_download_url(url, approved)

    def test_notification_gate_and_escaping(self):
        with self.assertRaises(GateError):
            notification_preview(BINDING, [])
        receipt = {"name": "<unsafe>", "lengthBytes": 1, "sha256": "a" * 64, "readback": True}
        rendered = notification_preview(BINDING, [receipt, receipt])
        self.assertIn("&lt;unsafe&gt;", rendered)
        self.assertNotIn("<unsafe>", rendered)


class EngineTests(unittest.TestCase):
    def setUp(self):
        self.api = Api()
        self.now = NOW
        self.saved = []
        self.blobs = {}
        self.engine = Engine(self.api, lambda binding, p: self.blobs.setdefault(p["name"], Blob()),
                             ROOT, clock=lambda: self.now)
        self.state = initial(BINDING, NOW)

    def save(self, value):
        self.saved.append(copy.deepcopy(value))

    def step(self):
        self.engine.step(self.state, self.save)

    def test_single_cohesive_success(self):
        self.step()
        self.assertEqual(self.saved[0]["effect"]["state"], "Intent")
        self.assertEqual(self.saved[1]["effect"]["state"], "Accepted")
        self.step()
        self.api.payload = b"original encrypted archive bytes"
        for _ in range(4):
            self.step()
        self.assertEqual(self.state["state"], "Verified")
        self.assertTrue(self.state["hold"])
        self.assertEqual(len(self.state["receipts"]), 2)
        self.assertEqual(len(self.api.posts), 3)
        self.assertTrue(all(b.reads == 1 for b in self.blobs.values()))
        self.step()
        self.assertEqual(len(self.api.posts), 3)

    def test_rehydrated_accepted_transfer_reads_existing_blob_without_post(self):
        self.step()
        self.step()
        self.api.payload = b"original encrypted archive bytes"
        self.step()
        persisted = copy.deepcopy(self.state)
        self.step()
        self.assertEqual(self.blobs[part()["name"]].creates, 1)
        self.state = persisted
        self.step()
        self.assertEqual(self.blobs[part()["name"]].creates, 1)
        self.assertEqual(self.blobs[part()["name"]].reads, 2)
        self.assertEqual(len(self.api.posts), 2)

    def test_destination_factory_error_closes_download_response(self):
        self.step()
        self.step()
        self.api.payload = b"original encrypted archive bytes"
        self.step()
        response = Response(self.api.payload)
        self.api.download = lambda action: response
        def fail(binding, part):
            raise OSError("Destination unavailable")
        self.engine.evidence = fail
        with self.assertRaises(OSError):
            self.step()
        self.assertTrue(response.closed)

    def test_post_timeout_is_uncertain_and_never_repeated(self):
        self.api.post_error = True
        self.step()
        self.assertEqual(self.state["state"], "Uncertain")
        self.step()
        self.assertEqual(len(self.api.posts), 1)
        self.assertEqual(self.state["effect"]["state"], "Intent")

    def test_crash_after_durable_intent_does_not_post(self):
        self.state["effect"] = {"state": "Intent", "path": "status", "started": NOW}
        self.step()
        self.assertEqual(self.state["state"], "Uncertain")
        self.assertEqual(self.api.posts, [])

    def test_initial_404_polls_same_id_without_new_post(self):
        self.step()
        self.api.error = 404
        self.step()
        self.now += 16
        self.step()
        self.assertEqual(len(self.api.posts), 1)
        self.assertEqual(self.api.gets, [ACTION, ACTION])
        self.now = NOW + 121
        with self.assertRaises(ApiError):
            self.step()
        self.assertEqual(len(self.api.posts), 1)

    def test_poll_waits_for_due_time(self):
        self.step()
        self.api.override = {"status": "InProgress"}
        self.step()
        self.step()
        self.assertEqual(len(self.api.gets), 1)
        self.now += 16
        self.step()
        self.assertEqual(len(self.api.gets), 2)
        self.assertEqual(len(self.api.posts), 1)

    def test_pending_action_timeout_no_new_post(self):
        self.step()
        self.api.override = {"status": "Pending"}
        self.now += 7201
        with self.assertRaises(GateError):
            self.step()
        self.assertEqual(len(self.api.posts), 1)

    def test_action_and_machine_binding(self):
        for override in ({"machineId": "b" * 40}, {"id": "different"}, {"type": "Other"},
                         {"commands": []}, {"status": "Failed"}):
            with self.subTest(override=override):
                self.setUp()
                self.step()
                self.api.override = override
                with self.assertRaises(GateError):
                    self.step()
                self.assertEqual(len(self.api.posts), 1)

    def test_exact_getfile_path_checked(self):
        self.step()
        self.api.last_path = r"C:\other"
        with self.assertRaises(GateError):
            self.step()

    def test_terminal_collection_preserved(self):
        self.step()
        fixture = ready()
        fixture["collectionState"] = "Partial"
        self.api.payload = json.dumps(fixture).encode()
        with self.assertRaises(GateError):
            self.step()
        self.assertTrue(self.state["hold"])
        self.assertEqual(self.blobs, {})

    def test_monitoring_uses_new_manifest_only_after_prior_success(self):
        fixture = ready()
        fixture["collectionState"] = "Requested"
        self.api.payload = json.dumps(fixture).encode()
        self.step()
        self.step()
        self.step()
        self.assertEqual(len(self.api.posts), 1)
        self.now += 61
        self.step()
        self.assertEqual(len(self.api.posts), 2)
        self.assertEqual(self.api.posts[0], self.api.posts[1])

    def test_global_deadline_stops_with_accepted_id(self):
        self.step()
        self.now += 21601
        self.step()
        self.assertEqual(self.state["state"], "Uncertain")
        self.assertEqual(self.state["effect"]["id"], ACTION)
        self.assertEqual(len(self.api.posts), 1)


if __name__ == "__main__":
    unittest.main()
