import copy
import json
import os
from pathlib import Path
import sys
import unittest
from unittest.mock import MagicMock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "function"))
from completion import Completion
from oscar import GateError, manifest
from test_oscar import BINDING


ENV = {"OSCAR_COMPLETION_ENABLED": "true",
       "OSCAR_MAILBOX_ID": "11111111-1111-4111-8111-111111111111",
       "OSCAR_RECIPIENTS": '["analyst@example.invalid"]',
       "OSCAR_CASE_TARGETS": "{}"}


class CompletionTests(unittest.TestCase):
    def setUp(self):
        self.env = patch.dict(os.environ, ENV)
        self.env.start()
        self.addCleanup(self.env.stop)
        store = MagicMock()
        store.config.cloud = "AzureCloud"
        self.completion = Completion(store, clock=lambda: 100)
        self.addCleanup(self.completion.close)
        self.state = {"binding": BINDING.copy(), "state": "Verified", "deadline": 1000,
                      "receipts": [{"name": "a", "sha256": "a" * 64, "lengthBytes": 1, "readback": True},
                                   {"name": "b", "sha256": "b" * 64, "lengthBytes": 2, "readback": True}]}
        self.saved = []

    def save(self, state):
        self.saved.append(copy.deepcopy(state))

    def test_submit_intent_precedes_mail_and_no_retry(self):
        c = self.completion
        with patch.object(c, "mail_readback", return_value=None), patch.object(c, "send") as send:
            def at_send(state):
                self.assertEqual(self.saved[-1]["completion"]["mail"]["state"], "Intent")
            send.side_effect = at_send
            c.step(self.state, self.save)
            c.step(self.state, self.save)
        self.assertEqual(send.call_count, 1)
        self.assertEqual(self.state["completion"]["mail"]["state"], "Submitted")

    def test_uncertain_submission_readback_can_complete_without_resend(self):
        c = self.completion
        found = {"state": "SentItemsVerified", "messageId": "synthetic", "deliveryVerified": False}
        with patch.object(c, "mail_readback", side_effect=[None, found]), \
                patch.object(c, "send", side_effect=TimeoutError) as send:
            c.step(self.state, self.save)
            self.assertEqual(self.state["completion"]["mail"]["state"], "UncertainSubmission")
            c.step(self.state, self.save)
            c.step(self.state, self.save)
        self.assertEqual(send.call_count, 1)
        self.assertEqual(self.state["state"], "Completed")
        self.assertFalse(self.state["completion"]["mail"]["deliveryVerified"])

    def test_no_unverified_mail(self):
        self.state["receipts"][1]["readback"] = False
        with patch.object(self.completion, "send") as send, self.assertRaises(GateError):
            self.completion.step(self.state, self.save)
        send.assert_not_called()

    def test_disabled_never_claims_completed(self):
        self.completion.enabled = False
        self.completion.step(self.state, self.save)
        self.assertEqual(self.state["state"], "AwaitingNotificationConfiguration")

    def test_no_case_for_different_machine(self):
        self.completion.targets = {"incident": "123"}
        self.completion.case_machine = "different"
        with self.assertRaisesRegex(GateError, "machine"):
            self.completion.step(self.state, self.save)

    def test_configuration_pinned(self):
        c = self.completion
        with patch.object(c, "mail_readback", return_value=None), patch.object(c, "send"):
            c.step(self.state, self.save)
        c.recipients = ["different@example.invalid"]
        with self.assertRaisesRegex(GateError, "configuration changed"):
            c.step(self.state, self.save)

    def test_comment_timeout_is_uncertain_not_reposted(self):
        c = self.completion
        c.targets = {"incident": "123"}
        c.case_machine = BINDING["machineId"]
        self.state["completion"] = {"mail": {"state": "SentItemsVerified"}}
        with patch.object(c, "comment", side_effect=TimeoutError) as comment:
            c.step(self.state, self.save)
        self.assertEqual(comment.call_count, 1)
        self.assertEqual(self.state["state"], "Uncertain")
        self.assertEqual(self.state["completion"]["incident"]["state"], "Intent")

    def test_mail_recipient_and_hash_readback(self):
        message = {"subject": self.completion.tag(self.state), "id": "test",
                   "toRecipients": [{"emailAddress": {"address": "analyst@example.invalid"}}],
                   "body": {"content": "a" * 64 + "b" * 64}}
        with patch.object(self.completion, "request", return_value={"value": [message]}):
            self.assertEqual(self.completion.mail_readback(self.state)["state"], "SentItemsVerified")
            message["toRecipients"][0]["emailAddress"]["address"] = "wrong@example.invalid"
            with self.assertRaises(GateError):
                self.completion.mail_readback(self.state)

    def test_vendor_part_tokens_may_differ_but_case_cannot(self):
        import ntpath
        root = r"C:\ProgramData\OscarLR"
        value = {"jobId": BINDING["jobId"], "device": BINDING["device"], "mode": "Real",
                 "collectionState": "Collected", "exitCode": 0, "lrRetrievalEligible": True,
                 "artifacts": []}
        for i in (1, 2):
            name = f"irrtOscarUpload_CASE_device_2_{str(i) * 40}.7z.00{i}"
            value["artifacts"].append({"name": name, "lengthBytes": i, "sha256": "a" * 64,
                                      "localPath": ntpath.join(root, BINDING["jobId"], "collected", name)})
        self.assertEqual(len(manifest(value, BINDING, root)), 2)
        value["artifacts"][1]["name"] = value["artifacts"][1]["name"].replace("CASE", "OTHER")
        value["artifacts"][1]["localPath"] = ntpath.join(root, BINDING["jobId"], "collected",
                                                       value["artifacts"][1]["name"])
        with self.assertRaises(GateError):
            manifest(value, BINDING, root)


if __name__ == "__main__":
    unittest.main()
