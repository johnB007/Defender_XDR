"""Offline invariants for the restricted existing results entry points."""
import json
import unittest
from pathlib import Path


class ManualTemplateTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.template = json.loads(Path(__file__).with_name("azuredeploy.json").read_text())
        cls.resources = cls.template["resources"]

    def test_exact_resource_scope(self):
        self.assertEqual(len(self.resources), 2)
        self.assertTrue(all(r["type"] == "Microsoft.Logic/workflows" for r in self.resources))

    def test_disabled_default(self):
        self.assertTrue(all(r["properties"]["state"] == "Disabled" for r in self.resources))

    def test_sas_disabled(self):
        for r in self.resources:
            self.assertEqual(r["properties"]["accessControl"]["triggers"]["sasAuthenticationPolicy"]["state"], "Disabled")

    def test_exact_caller_claims(self):
        for r in self.resources:
            policies = r["properties"]["accessControl"]["triggers"]["openAuthenticationPolicies"]["policies"]
            self.assertEqual(set(policies), {"ApprovedOperator"})
            self.assertEqual({c["name"] for c in policies["ApprovedOperator"]["claims"]}, {"iss", "aud", "oid", "tid"})

    def test_forced_existing_results(self):
        for r in self.resources:
            body = r["properties"]["definition"]["actions"]["Put_Request"]["inputs"]["body"]
            self.assertEqual(body["mode"], "adopt")
            self.assertIs(body["smoke"], True)
            self.assertEqual(body["evidenceJobId"], "@parameters('EvidenceJobId')")

    def test_explicit_payload_gate(self):
        for r in self.resources:
            actions = r["properties"]["definition"]["actions"]
            schema = actions["Validate_Request"]["inputs"]["schema"]
            self.assertFalse(schema["additionalProperties"])
            self.assertEqual(schema["required"], ["requestId"])
            self.assertEqual(set(schema["properties"]), {"requestId"})
            self.assertNotIn("pattern", schema["properties"]["requestId"])
            self.assertEqual(actions["Put_Request"]["runAfter"], {"Validate_Request": ["Succeeded"]})

    def test_no_overwrite_or_retry(self):
        for r in self.resources:
            inputs = r["properties"]["definition"]["actions"]["Put_Request"]["inputs"]
            self.assertEqual(inputs["headers"]["If-None-Match"], "*")
            self.assertEqual(inputs["retryPolicy"], {"type": "none"})
            self.assertIn("uriComponent(triggerBody()", inputs["uri"])

    def test_managed_identity_only(self):
        for r in self.resources:
            auth = r["properties"]["definition"]["actions"]["Put_Request"]["inputs"]["authentication"]
            self.assertEqual(auth, {"type": "ManagedServiceIdentity", "audience": "https://storage.azure.com/"})

    def test_no_invented_device_targets(self):
        device = self.resources[1]["properties"]["definition"]["actions"]["Put_Request"]["inputs"]["body"]
        self.assertEqual(device["source"], "device")
        self.assertEqual(device["xdr"], {})
        alert = self.resources[0]["properties"]["definition"]["actions"]["Put_Request"]["inputs"]["body"]
        self.assertEqual(set(alert["xdr"]), {"incidentId", "alertId", "sentinelIncidentArmId"})

    def test_response_is_admission_only(self):
        for r in self.resources:
            response = r["properties"]["definition"]["actions"]["Queued_Not_Completed"]["inputs"]
            self.assertEqual(response["statusCode"], 202)
            self.assertEqual(response["body"]["state"], "QueuedNotCompleted")
            self.assertIs(response["body"]["collectionDispatched"], False)


if __name__ == "__main__":
    unittest.main()
