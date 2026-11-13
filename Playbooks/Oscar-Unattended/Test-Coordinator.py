"""Offline template contract tests. Not a Logic Apps runtime emulator or smoke test."""
import json
import re
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parent
TEMPLATE = json.loads((ROOT / "azuredeploy.json").read_text(encoding="utf-8"))
WORKFLOW = TEMPLATE["resources"][0]
DEFINITION = WORKFLOW["properties"]["definition"]


def flatten(actions):
    result = {}
    for name, action in actions.items():
        if name in result:
            raise AssertionError("Duplicate action name")
        result[name] = action
        result.update(flatten(action.get("actions", {})))
        result.update(flatten(action.get("else", {}).get("actions", {})))
    return result


ACTIONS = flatten(DEFINITION["actions"])


class AdmissionSimulation:
    """Failure injection model driven by the template policy, not cloud execution."""
    def __init__(self):
        self.claims = set()
        self.posts = 0

    def invoke(self, job, lose_response=False, fail_before_post=False):
        # Extract the literal removals used by the actual workflow expression.
        expression = ACTIONS["Validate_admission"]["expression"]
        allowed = re.findall(r",'([0-9a-f])',''", expression)
        remaining = job
        for character in allowed:
            remaining = remaining.replace(character, "")
        if len(job) != 32 or remaining:
            return "AdmissionRejected"
        if job in self.claims:
            return "ClaimRejected"
        assert ACTIONS["Claim_admission"]["inputs"]["headers"]["If-None-Match"] == "*"
        self.claims.add(job)
        if fail_before_post:
            return "NeedsReconciliation"
        assert ACTIONS["Dispatch_collection"]["inputs"]["retryPolicy"] == {"type": "none"}
        self.posts += 1
        return "NeedsReconciliation" if lose_response else "LaunchAccepted"


class CoordinatorContract(unittest.TestCase):
    def test_consumption_disabled_existing_identity_only(self):
        self.assertEqual(len(TEMPLATE["resources"]), 1)
        self.assertEqual(WORKFLOW["type"], "Microsoft.Logic/workflows")
        self.assertEqual(WORKFLOW["properties"]["state"], "Disabled")
        self.assertEqual(WORKFLOW["identity"]["type"], "UserAssigned")

    def test_authentication_disallows_sas_and_pins_operator(self):
        policy = WORKFLOW["properties"]["accessControl"]["triggers"]
        self.assertEqual(policy["sasAuthenticationPolicy"]["state"], "Disabled")
        claims = policy["openAuthenticationPolicies"]["policies"]["ApprovedOperator"]["claims"]
        self.assertEqual({value["name"] for value in claims}, {"iss", "tid", "aud", "oid"})

    def test_explicit_schema_rejects_extra_fields(self):
        schema = ACTIONS["Admission_schema"]["inputs"]["schema"]
        self.assertFalse(schema["additionalProperties"])
        self.assertEqual(schema["required"], ["jobId"])
        self.assertEqual(set(schema["properties"]), {"jobId"})

    def test_claim_precedes_any_endpoint_post(self):
        self.assertEqual(ACTIONS["Read_device"]["runAfter"], {"Claim_admission": ["Succeeded"]})
        self.assertEqual(ACTIONS["Pinned_device"]["runAfter"], {"Read_device": ["Succeeded"]})
        self.assertIn("Dispatch_collection", ACTIONS["Pinned_device"]["actions"])
        self.assertEqual(ACTIONS["Claim_admission"]["inputs"]["headers"]["If-None-Match"], "*")

    def test_fixed_temporary_launch_and_status_only(self):
        launch = ACTIONS["Dispatch_collection"]["inputs"]["body"]["Commands"]
        self.assertEqual(len(launch), 1)
        self.assertEqual(launch[0]["type"], "RunScript")
        self.assertIn("-Action Start -Mode Real -TemporaryTask -JobId ", launch[0]["params"][1]["value"])
        status = ACTIONS["Status_Post"]["inputs"]["body"]["Commands"]
        self.assertIn("-Action Status -JobId ", status[0]["params"][1]["value"])
        getfile = ACTIONS["Chunk_Post"]["inputs"]["body"]["Commands"]
        self.assertEqual(len(getfile), 1)
        self.assertEqual(getfile[0]["params"][0]["value"], "@items('Chunks')?['localPath']")

    def test_every_http_action_is_no_retry_and_secured(self):
        for action in ACTIONS.values():
            if action["type"] == "Http":
                self.assertEqual(action["inputs"]["retryPolicy"], {"type": "none"})
                if "authentication" in action["inputs"]:
                    self.assertEqual(action["inputs"]["authentication"]["type"], "ManagedServiceIdentity")
                else:
                    self.assertIn(action, [ACTIONS["Status_Download"], ACTIONS["Stage_Download"]])
                self.assertEqual(action["runtimeConfiguration"]["secureData"]["properties"], ["inputs", "outputs"])

    def test_poll_is_bounded_and_device_checked(self):
        poll = ACTIONS["Poll_launch"]
        self.assertEqual(poll["limit"], {"count": 80, "timeout": "PT25M"})
        self.assertIn("machineId", ACTIONS["Update_action_state"]["inputs"]["value"])
        self.assertIn("commandStatus", ACTIONS["Validate_launch_result"]["expression"])
        self.assertIn("Completed", ACTIONS["Validate_launch_result"]["expression"])

    def test_accepted_action_is_durably_recorded_before_polling(self):
        record = ACTIONS["Record_action"]
        self.assertEqual(record["inputs"]["headers"]["If-None-Match"], "*")
        self.assertIn("actionId", record["inputs"]["body"])
        self.assertEqual(ACTIONS["Poll_launch"]["runAfter"], {"Record_action": ["Succeeded"]})

    def test_uncertain_operations_require_reconciliation(self):
        for name in ("Dispatch_uncertain", "Action_record_uncertain", "Launch_poll_incomplete", "Status_Uncertain", "Stage_Uncertain", "Chunk_Uncertain"):
            inputs = ACTIONS[name]["inputs"]
            error = inputs.get("runError", inputs.get("content"))
            self.assertEqual(error["code"], "NeedsReconciliation")

    def test_no_completion_or_email_claim(self):
        self.assertEqual(TEMPLATE["parameters"]["MailEnabled"]["defaultValue"], False)
        self.assertEqual(TEMPLATE["parameters"]["MailSenderVerified"]["defaultValue"], False)
        self.assertEqual(ACTIONS["Send_completion"]["inputs"]["path"], "/v2/Mail")
        self.assertFalse(ACTIONS["Record_mail_acceptance"]["inputs"]["body"]["delivered"])
        self.assertFalse(ACTIONS["Record_mail_acceptance"]["inputs"]["body"]["independentOriginalHashVerified"])
        self.assertNotIn("messageId", ACTIONS["Record_mail_acceptance"]["inputs"]["body"])
        self.assertIn("body('Admission_schema')?['jobId']", ACTIONS["Send_completion"]["inputs"]["body"]["Subject"])
        self.assertEqual(DEFINITION["outputs"], {})

    def test_loops_are_sequential_and_bounded(self):
        for name in ("Originals", "Chunks"):
            self.assertEqual(ACTIONS[name]["operationOptions"], "Sequential")
        for name in ("Status_Poll", "Stage_Poll", "Chunk_Poll", "Poll_collection"):
            self.assertIn("count", ACTIONS[name]["limit"])
            self.assertIn("timeout", ACTIONS[name]["limit"])

    def test_copy_receipt_is_pinned_and_not_hash_verified(self):
        self.assertEqual(ACTIONS["Copy_transport"]["inputs"]["body"]["commandIndex"], 0)
        self.assertIn("CopyBlobEndpoint", ACTIONS["Validate_copy"]["inputs"]["content"]["accepted"])
        self.assertIn("transport-copy-complete", ACTIONS["Validate_copy"]["inputs"]["content"]["accepted"])
        self.assertFalse(ACTIONS["Save_copy_receipt"]["inputs"]["body"]["independentOriginalHashVerified"])

    def test_decoder_is_embedded_only_for_metadata(self):
        source = (ROOT / "Decode-OscarTranscript.js").read_text()
        for prefix in ("Status", "Stage"):
            self.assertTrue(ACTIONS[prefix + "_Decode"]["inputs"]["code"].startswith(source))
        self.assertNotIn("Chunk_Decode", ACTIONS)

    def test_no_terminate_inside_loops(self):
        def check(actions, loop=False):
            for action in actions.values():
                if loop:
                    self.assertNotEqual(action["type"], "Terminate")
                nested = loop or action["type"] in ("Foreach", "Until")
                check(action.get("actions", {}), nested)
                check(action.get("else", {}).get("actions", {}), nested)
        check(DEFINITION["actions"])

    def test_consumption_nesting_limit(self):
        def depth(actions, level=0):
            return max([level] + [depth(action.get("actions", {}), level + 1)
                       for action in actions.values()] +
                       [depth(action.get("else", {}).get("actions", {}), level + 1)
                       for action in actions.values()])
        self.assertLessEqual(depth(DEFINITION["actions"]), 8)

    def test_rebuild_is_deterministic(self):
        import runpy
        builder = runpy.run_path(str(ROOT / "Build-Coordinator.py"))
        self.assertEqual(builder["build"](), TEMPLATE)

    def test_consumption_code_limit_is_reported_and_launch_inhibited(self):
        import runpy
        builder = runpy.run_path(str(ROOT / "Build-Coordinator.py"))
        blockers = builder["consumption_blockers"](TEMPLATE)
        self.assertEqual({value["action"] for value in blockers},
                         {"Status_Decode", "Stage_Decode", "Validate_status", "Validate_stage"})
        self.assertTrue(all(value["characters"] > value["limit"] == 1024 for value in blockers))
        self.assertTrue(ACTIONS["Validate_admission"]["expression"].startswith("@and(false,"))
        self.assertEqual(TEMPLATE["metadata"]["preparationStatus"], "Blocked_NotDeployable")

    def test_replay_does_not_dispatch(self):
        model = AdmissionSimulation()
        self.assertEqual(model.invoke("a" * 32), "LaunchAccepted")
        self.assertEqual(model.invoke("a" * 32), "ClaimRejected")
        self.assertEqual(model.posts, 1)

    def test_lost_response_does_not_dispatch_twice(self):
        model = AdmissionSimulation()
        self.assertEqual(model.invoke("a" * 32, lose_response=True), "NeedsReconciliation")
        self.assertEqual(model.invoke("a" * 32), "ClaimRejected")
        self.assertEqual(model.posts, 1)

    def test_crash_before_dispatch_stays_reserved(self):
        model = AdmissionSimulation()
        self.assertEqual(model.invoke("a" * 32, fail_before_post=True), "NeedsReconciliation")
        self.assertEqual(model.invoke("a" * 32), "ClaimRejected")
        self.assertEqual(model.posts, 0)

    def test_invalid_jobs_cannot_claim_or_dispatch(self):
        model = AdmissionSimulation()
        for job in ("A" * 32, "g" * 32, "../" + "a" * 29, "a" * 31, "a" * 33, ""):
            self.assertEqual(model.invoke(job), "AdmissionRejected")
        self.assertEqual(model.posts, 0)
        self.assertEqual(model.claims, set())

    def test_hex_admission_accepts_each_allowed_character(self):
        for character in "0123456789abcdef":
            self.assertEqual(AdmissionSimulation().invoke(character * 32), "LaunchAccepted")


if __name__ == "__main__":
    unittest.main(verbosity=2)
