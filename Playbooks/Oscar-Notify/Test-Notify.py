"""Local notification boundary checks. No send, deployment or network calls."""
import json
import pathlib
import re
import unittest


ROOT = pathlib.Path(__file__).parent
TEMPLATE = json.loads((ROOT / "azuredeploy.json").read_text(encoding="utf-8"))
WORKFLOW = TEMPLATE["resources"][0]
PROPERTIES = WORKFLOW["properties"]
DEFINITION = PROPERTIES["definition"]
ACTIONS = DEFINITION["actions"]


class NotifyContract(unittest.TestCase):
    def test_existing_connection_only_no_grants(self):
        self.assertEqual(len(TEMPLATE["resources"]), 1)
        self.assertNotIn("identity", WORKFLOW)
        self.assertEqual(WORKFLOW["type"], "Microsoft.Logic/workflows")
        self.assertNotIn("defaultValue", TEMPLATE["parameters"]["MailConnectionId"])

    def test_disabled_default(self):
        self.assertEqual(TEMPLATE["parameters"]["WorkflowState"]["defaultValue"], "Disabled")
        self.assertEqual(PROPERTIES["state"], "[parameters('WorkflowState')]")

    def test_operator_and_tenant_pinned_sas_disabled(self):
        triggers = PROPERTIES["accessControl"]["triggers"]
        self.assertEqual(triggers["sasAuthenticationPolicy"]["state"], "Disabled")
        claims = triggers["openAuthenticationPolicies"]["policies"]["ApprovedOperator"]["claims"]
        self.assertEqual({c["name"] for c in claims}, {"iss", "aud", "oid", "tid"})
        self.assertIn({"name": "oid", "value": "[parameters('OperatorObjectId')]"}, claims)

    def test_no_user_recipient_subject_or_html(self):
        schema = ACTIONS["Parse_request"]["inputs"]["schema"]
        self.assertFalse(schema["additionalProperties"])
        self.assertEqual(set(schema["required"]), set(schema["properties"]))
        self.assertEqual(set(schema["properties"]),
                         {"jobId", "device", "originalPartCount", "totalOriginalBytes", "chunkCount"})
        send = ACTIONS["Send_email"]["inputs"]["body"]
        self.assertEqual(send["To"], "@parameters('Recipient')")
        self.assertNotIn("From", send)
        self.assertNotIn("Attachments", send)
        self.assertNotIn("['device']", send["Body"])

    def test_canonical_job_identity(self):
        schema = ACTIONS["Parse_request"]["inputs"]["schema"]["properties"]["jobId"]
        for value in ["a" * 32, "0123456789abcdef" * 2]:
            self.assertRegex(value, schema["pattern"])
        for value in ["A" * 32, "<script>" + "x" * 24, "a" * 31, "a" * 33, "g" * 32]:
            self.assertIsNone(re.fullmatch(schema["pattern"], value))
        gate = ACTIONS["Require_job_identity"]
        self.assertIn("parameters('DeviceName')", gate["expression"])
        self.assertEqual(gate["else"]["actions"]["Reject_job"]["type"], "Terminate")

    def test_metadata_bounds(self):
        fields = ACTIONS["Parse_request"]["inputs"]["schema"]["properties"]
        self.assertEqual(fields["originalPartCount"]["maximum"], 32)
        self.assertEqual(fields["chunkCount"]["maximum"], 512)
        for field in ("originalPartCount", "chunkCount", "totalOriginalBytes"):
            self.assertEqual(fields[field]["type"], "integer")
            self.assertEqual(fields[field]["minimum"], 1)

    def test_no_inline_code_dependency(self):
        self.assertNotIn("JavaScriptCode", json.dumps(TEMPLATE))
        self.assertNotIn("integrationAccount", json.dumps(TEMPLATE))

    def test_synchronous_request_has_no_concurrency_control(self):
        manual = DEFINITION["triggers"]["manual"]
        self.assertNotIn("concurrency", manual["runtimeConfiguration"])
        self.assertNotIn("operationOptions", ACTIONS["Return_acceptance"])

    def test_send_after_validation_without_retry(self):
        send = ACTIONS["Send_email"]
        self.assertEqual(send["runAfter"], {"Require_job_identity": ["Succeeded"]})
        self.assertEqual(send["inputs"]["path"], "/v2/Mail")
        self.assertEqual(send["inputs"]["retryPolicy"], {"type": "none"})
        self.assertEqual(ACTIONS["Require_job_identity"]["runAfter"], {"Parse_request": ["Succeeded"]})

    def test_acceptance_is_not_delivery(self):
        receipt = ACTIONS["Return_acceptance"]["inputs"]["body"]
        self.assertEqual(receipt["state"], "ConnectorAccepted")
        self.assertFalse(receipt["emailDeliveryVerified"])
        self.assertNotIn("messageId", receipt)
        self.assertEqual(ACTIONS["Return_acceptance"]["runAfter"], {"Send_email": ["Succeeded"]})
        self.assertIn("does not independently verify", ACTIONS["Send_email"]["inputs"]["body"]["Body"])

    def test_sensitive_inputs_outputs_secured(self):
        self.assertEqual(ACTIONS["Parse_request"]["runtimeConfiguration"]["secureData"]["properties"],
                         ["inputs"])
        self.assertEqual(ACTIONS["Return_acceptance"]["runtimeConfiguration"]["secureData"]["properties"],
                         ["inputs"])
        for name in ("Send_email",):
            self.assertEqual(ACTIONS[name]["runtimeConfiguration"]["secureData"]["properties"],
                             ["inputs", "outputs"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
