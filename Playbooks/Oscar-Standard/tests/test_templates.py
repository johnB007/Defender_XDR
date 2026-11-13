import ast
import json
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]


def load(name):
    return json.loads((ROOT / name).read_text(encoding="utf-8"))


def actions(value):
    for action in value.values():
        yield action
        yield from actions(action.get("actions", {}))
        yield from actions(action.get("else", {}).get("actions", {}))


class TemplateTests(unittest.TestCase):
    def test_all_authored_json_and_python_parse(self):
        for folder in ("function", "standard", "tests"):
            for path in (ROOT / folder).rglob("*"):
                if path.suffix == ".json":
                    json.loads(path.read_text(encoding="utf-8"))
                if path.suffix == ".py":
                    ast.parse(path.read_text(encoding="utf-8"))
        load("azuredeploy.json")
        load("azuredeploy.parameters.example.json")
        load("hosting.json")

    def test_hosting_foundation_is_separate_and_has_no_access_grants(self):
        template = load("hosting.json")
        types = [r["type"] for r in template["resources"]]
        self.assertEqual(types.count("Microsoft.Web/serverfarms"), 2)
        self.assertEqual(types.count("Microsoft.Storage/storageAccounts"), 1)
        self.assertEqual(types.count("Microsoft.KeyVault/vaults"), 1)
        self.assertEqual(types.count("Microsoft.KeyVault/vaults/secrets"), 1)
        self.assertEqual(len(types), 5)
        plans = [r for r in template["resources"] if r["type"] == "Microsoft.Web/serverfarms"]
        self.assertEqual({p["sku"]["name"] for p in plans}, {"WS1", "EP1"})
        for plan in plans:
            self.assertEqual(plan["sku"]["capacity"], 1)
            self.assertEqual(plan["properties"]["maximumElasticWorkerCount"], 1)
            self.assertEqual(plan["properties"]["reserved"], plan["sku"]["name"] == "EP1")
        text = json.dumps(template).lower()
        for forbidden in ("roleassignments", "microsoft.web/sites", "microsoft.compute/",
                          "managementpolicies", "oscar-evidence", "oscar-results"):
            self.assertNotIn(forbidden, text)

    def test_runtime_storage_key_is_vault_only_and_never_an_output(self):
        template = load("hosting.json")
        storage = next(r for r in template["resources"]
                       if r["type"] == "Microsoft.Storage/storageAccounts")
        self.assertEqual(storage["name"], "[variables('storageName')]")
        self.assertFalse(storage["properties"]["allowBlobPublicAccess"])
        self.assertTrue(storage["properties"]["allowSharedKeyAccess"])
        self.assertTrue(storage["properties"]["supportsHttpsTrafficOnly"])
        vault = next(r for r in template["resources"] if r["type"] == "Microsoft.KeyVault/vaults")
        self.assertTrue(vault["properties"]["enableRbacAuthorization"])
        self.assertTrue(vault["properties"]["enablePurgeProtection"])
        for resource in template["resources"]:
            if "listKeys(" in json.dumps(resource):
                self.assertEqual(resource["type"], "Microsoft.KeyVault/vaults/secrets")
        outputs = json.dumps(template["outputs"])
        self.assertNotIn("listKeys(", outputs)
        self.assertNotIn("AccountKey=", outputs)

    def test_single_standard_stateful_flow_and_no_consumption(self):
        workflows = list((ROOT / "standard").rglob("workflow.json"))
        self.assertEqual(len(workflows), 1)
        flow = load("standard/Oscar/workflow.json")
        self.assertEqual(flow["kind"], "Stateful")
        self.assertEqual(len(flow["definition"]["triggers"]), 1)
        template = load("azuredeploy.json")
        types = {r["type"] for r in template["resources"]}
        self.assertEqual(types, {"Microsoft.Web/sites", "Microsoft.Web/sites/config"})
        self.assertTrue(any("workflowapp" in r.get("kind", "") for r in template["resources"]))
        self.assertNotIn("Microsoft.Logic/workflows", types)

    def test_no_post_retry_or_file_payload_in_logic_app(self):
        workflow = load("standard/Oscar/workflow.json")
        for action in actions(workflow["definition"]["actions"]):
            if action["type"] == "Http":
                self.assertEqual(action["inputs"]["authentication"]["type"], "ManagedServiceIdentity")
                self.assertEqual(action["runtimeConfiguration"]["secureData"]["properties"], ["inputs", "outputs"])
                if action["inputs"]["method"] == "POST":
                    self.assertEqual(action["inputs"]["retryPolicy"], {"type": "none"})
        text = json.dumps(workflow).lower()
        for forbidden in ("runliveresponse", "getliveresponseresultdownloadlink", "putfile",
                          "runscript", "sendmail", "sas", "base64"):
            self.assertNotIn(forbidden, text)
        self.assertEqual(workflow["definition"]["actions"]["Poll"]["limit"], {"count": 400, "timeout": "PT7H"})

    def test_authentication_has_no_open_path_exclusions(self):
        template = load("azuredeploy.json")
        configs = [r for r in template["resources"] if r["type"] == "Microsoft.Web/sites/config"]
        self.assertEqual(len(configs), 2)
        for config in configs:
            p = config["properties"]
            self.assertTrue(p["platform"]["enabled"])
            self.assertTrue(p["globalValidation"]["requireAuthentication"])
            self.assertEqual(p["globalValidation"]["unauthenticatedClientAction"], "Return401")
            self.assertNotIn("excludedPaths", p["globalValidation"])
            validation = p["identityProviders"]["azureActiveDirectory"]["validation"]
            self.assertTrue(validation["allowedAudiences"])
            self.assertTrue(validation["defaultAuthorizationPolicy"]["allowedPrincipals"]["identities"])
        for resource in template["resources"]:
            if resource["type"] == "Microsoft.Web/sites":
                settings = {s["name"]: s["value"] for s in resource["properties"]["siteConfig"]["appSettings"]}
                if "workflowapp" in resource["kind"]:
                    self.assertEqual(settings["Workflows.Oscar.FlowState"], "Disabled")
                else:
                    self.assertEqual(settings["AzureWebJobs.worker.Disabled"], "true")
                    self.assertEqual(settings["AzureWebJobs.recovery.Disabled"], "true")

    def test_no_delete_lifecycle_role_assignments_or_virtual_machine(self):
        text = json.dumps(load("azuredeploy.json")).lower()
        for forbidden in ("roleassignments", "virtualmachines", "managementpolicies", "listkeys("):
            self.assertNotIn(forbidden, text)
        tree = ast.parse((ROOT / "function" / "azure_adapter.py").read_text())
        names = {node.attr for node in ast.walk(tree) if isinstance(node, ast.Attribute)}
        self.assertNotIn("delete_blob", names)
        self.assertNotIn("delete_container", names)

    def test_synthetic_parameters_are_complete(self):
        template = load("azuredeploy.json")["parameters"]
        supplied = load("azuredeploy.parameters.example.json")["parameters"]
        self.assertTrue(set(supplied).issubset(template))
        self.assertTrue(all(name in supplied or "defaultValue" in value for name, value in template.items()))
        self.assertEqual(load("standard/connections.json")["managedApiConnections"], {})


if __name__ == "__main__":
    unittest.main()
