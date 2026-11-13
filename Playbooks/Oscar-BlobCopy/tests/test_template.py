import json
import pathlib
import unittest


ROOT = pathlib.Path(__file__).resolve().parents[1]
TEMPLATE = json.loads((ROOT / "azuredeploy.json").read_text(encoding="utf-8"))
WORKFLOW = next(r for r in TEMPLATE["resources"] if r["type"] == "Microsoft.Logic/workflows")
DEFINITION = WORKFLOW["properties"]["definition"]
ACTIONS = DEFINITION["actions"]
TRANSFER = ACTIONS["Transfer"]["actions"]


class TemplateTests(unittest.TestCase):
    def test_no_dedicated_compute_or_storage_account(self):
        types = {r["type"] for r in TEMPLATE["resources"]}
        self.assertEqual(types, {
            "Microsoft.Logic/workflows",
            "Microsoft.Storage/storageAccounts/blobServices/containers",
            "Microsoft.Authorization/roleDefinitions",
            "Microsoft.Authorization/roleAssignments",
        })

    def test_private_default_disabled_and_operator_bound(self):
        self.assertEqual(TEMPLATE["parameters"]["WorkflowState"]["defaultValue"], "Disabled")
        controls = WORKFLOW["properties"]["accessControl"]["triggers"]
        self.assertEqual(controls["sasAuthenticationPolicy"]["state"], "Disabled")
        claims = controls["openAuthenticationPolicies"]["policies"]["ApprovedOperator"]["claims"]
        self.assertEqual({c["name"] for c in claims}, {"iss", "aud", "oid", "tid"})
        container = next(r for r in TEMPLATE["resources"] if r["type"].endswith("/containers"))
        self.assertEqual(container["properties"]["publicAccess"], "None")

    def test_request_has_runtime_admission(self):
        schema = ACTIONS["Parse_request"]["inputs"]["schema"]
        self.assertFalse(schema["additionalProperties"])
        self.assertEqual(schema["required"], ["actionId", "commandIndex"])
        self.assertEqual(schema["properties"]["commandIndex"]["minimum"], 0)
        self.assertIn("Parse_request", ACTIONS["Initialize_state"]["runAfter"])
        self.assertEqual(TRANSFER["Return_result"]["operationOptions"], "Asynchronous")
        self.assertEqual(ACTIONS["Return_failure"]["operationOptions"], "Asynchronous")

    def test_only_completed_getfile_for_pinned_machine(self):
        gate = TRANSFER["Require_completed_GetFile"]["expression"]
        for required in ("MachineId", "Succeeded", "LiveResponse", "Match_command"):
            self.assertIn(required, gate)
        query = TRANSFER["Match_command"]["inputs"]["where"]
        for required in ("GetFile", "Completed", "commandIndex"):
            self.assertIn(required, query)
        text = json.dumps(DEFINITION)
        self.assertNotIn("/runliveresponse", text)
        self.assertNotIn("RunScript", text)

    def test_server_copy_no_body_no_blind_retry(self):
        start = TRANSFER["Create_or_resume"]["actions"]["Start_copy"]
        self.assertEqual(start["inputs"]["method"], "PUT")
        self.assertNotIn("body", start["inputs"])
        self.assertEqual(start["inputs"]["retryPolicy"], {"type": "none"})
        self.assertEqual(start["inputs"]["headers"]["If-None-Match"], "*")
        self.assertIn("x-ms-source-if-match", start["inputs"]["headers"])
        self.assertEqual(start["operationOptions"], "DisableAsyncPattern")

    def test_source_pinned_and_signed_url_hidden(self):
        self.assertIn("SourceBlobHost", TRANSFER["Require_source_host"]["expression"])
        for name in ("Get_download_URL", "Source_properties"):
            self.assertEqual(TRANSFER[name]["runtimeConfiguration"]["secureData"]["properties"],
                             ["inputs", "outputs"])
        start = TRANSFER["Create_or_resume"]["actions"]["Start_copy"]
        self.assertEqual(start["runtimeConfiguration"]["secureData"]["properties"],
                         ["inputs", "outputs"])

    def test_poll_has_deadline_and_identity_check(self):
        poll = TRANSFER["Poll_copy"]
        self.assertEqual(poll["limit"], {"count": 60, "timeout": "PT20M"})
        self.assertEqual(poll["operationOptions"], "FailWhenLimitsReached")
        self.assertIn("x-ms-copy-id", poll["actions"]["Set_copy_status"]["inputs"]["value"])
        self.assertIn("Content-Length", TRANSFER["Require_success_and_length"]["expression"])
        self.assertEqual(TRANSFER["Post_incident_comment"]["runAfter"], {"Analyst_link": ["Succeeded"]})
        self.assertEqual(TRANSFER["Analyst_link"]["runAfter"], {"Require_success_and_length": ["Succeeded"]})

    def test_no_grants_to_delete_or_keys(self):
        roles = [r for r in TEMPLATE["resources"] if r["type"].endswith("/roleDefinitions")]
        self.assertEqual(len(roles), 2)
        permissions = json.dumps([r["properties"]["permissions"] for r in roles]).lower()
        for denied in ("delete", "listkeys", "generateuserdelegationkey", '"*"'):
            self.assertNotIn(denied, permissions)

    def test_no_archive_integrity_claim_or_public_link(self):
        result = TRANSFER["Return_result"]["inputs"]["body"]
        self.assertFalse(result["originalIntegrityVerified"])
        self.assertIn(".mde-download", TRANSFER["Destination_URI"]["inputs"])
        comment = TRANSFER["Post_incident_comment"]["inputs"]["body"]["properties"]["message"]
        self.assertIn("may require GZip decoding", comment)
        self.assertIn("not completion of every archive part", comment)


if __name__ == "__main__":
    unittest.main()
