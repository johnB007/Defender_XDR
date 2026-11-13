"""Build disabled Consumption transfer slice. No Azure operations.

Parent owns decodeOscarTranscript. Default to the reviewed local sibling.
"""
import argparse
import copy
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SECURE = {"secureData": {"properties": ["inputs", "outputs"]}}


def after(name):
    return {name: ["Succeeded"]} if name else {}


def stop(code, message, dependency=None):
    return {"type": "Terminate", "inputs": {"runStatus": "Failed",
            "runError": {"code": code, "message": message}}, "runAfter": after(dependency)}


def http(method, uri, audience, dependency=None, body=None, headers=None):
    inputs = {"method": method, "uri": uri, "retryPolicy": {"type": "none"}}
    if audience:
        inputs["authentication"] = {"type": "ManagedServiceIdentity", "audience": audience,
                                    "identity": "@parameters('IdentityResourceId')"}
    if body is not None:
        inputs["body"] = body
    if headers:
        inputs["headers"] = headers
    return {"type": "Http", "inputs": inputs, "runAfter": after(dependency),
            "runtimeConfiguration": copy.deepcopy(SECURE)}


def receipt(path, body, dependency):
    return http("PUT", "@concat(parameters('BlobEndpoint'),parameters('AdmissionContainer')," + path + ")",
                "https://storage.azure.com/", dependency, body,
                {"x-ms-version": "2023-11-03", "x-ms-blob-type": "BlockBlob",
                 "If-None-Match": "*", "Content-Type": "application/json"})


def guarded(condition, dependency, code):
    return {"type": "If", "expression": condition, "actions": {},
            "else": {"actions": {code: stop(code, "Preserve admission and action receipts. Do not redispatch collection.")}},
            "runAfter": after(dependency)}


def add_lr(actions, prefix, commands, dependency, receipt_path, metadata=False, decoder=""):
    """One no retry POST, immutable action receipt, serialized bounded polling."""
    state = prefix + "State"
    actions[prefix + "_Reset"] = {"type": "SetVariable", "inputs": {"name": state, "value": "Pending"},
                                 "runAfter": after(dependency)}
    actions[prefix + "_Post"] = http(
        "POST", "@concat('https://api.security.microsoft.com/api/machines/',parameters('MachineId'),'/runliveresponse')",
        "https://api.securitycenter.microsoft.com", prefix + "_Reset",
        {"Comment": "@concat('Oscar " + prefix + " ',body('Admission_schema')?['jobId'])", "Commands": commands})
    uncertain = stop("NeedsReconciliation", "Uncertain LR POST. Preserve admission. No automatic POST replay.")
    uncertain["runAfter"] = {prefix + "_Post": ["Failed", "TimedOut"]}
    actions[prefix + "_Uncertain"] = uncertain
    actions[prefix + "_Receipt"] = receipt(receipt_path, {
        "jobId": "@body('Admission_schema')?['jobId']", "machineId": "@parameters('MachineId')",
        "actionId": "@body('" + prefix + "_Post')?['id']", "runId": "@workflow().run.name",
        "stage": prefix}, prefix + "_Post")
    read = http("GET", "@concat('https://api.security.microsoft.com/api/machineactions/',encodeURIComponent(body('" +
                prefix + "_Post')?['id']))", "https://api.securitycenter.microsoft.com", prefix + "_Delay")
    actions[prefix + "_Poll"] = {
        "type": "Until", "expression": "@contains(createArray('Succeeded','Failed','Cancelled','TimeOut'),variables('" + state + "'))",
        "limit": {"count": 80, "timeout": "PT25M"}, "runAfter": after(prefix + "_Receipt"),
        "actions": {
            prefix + "_Delay": {"type": "Wait", "inputs": {"interval": {"count": 15, "unit": "Second"}}, "runAfter": {}},
            prefix + "_Read": read,
            prefix + "_Set": {"type": "SetVariable", "inputs": {"name": state, "value":
                "@if(and(equals(body('" + prefix + "_Read')?['id'],body('" + prefix + "_Post')?['id']),equals(body('" +
                prefix + "_Read')?['machineId'],parameters('MachineId'))),coalesce(body('" + prefix +
                "_Read')?['status'],'Unknown'),'Failed')"}, "runAfter": after(prefix + "_Read")}
        }}
    actions[prefix + "_CompletedCommands"] = {"type": "Query", "inputs": {
        "from": "@coalesce(body('" + prefix + "_Read')?['commands'],json('[]'))",
        "where": "@and(equals(item()?['index'],0),equals(item()?['commandStatus'],'Completed'),empty(item()?['errors']),equals(item()?['command']?['type'],'" +
                 ("RunScript" if metadata else "GetFile") + "'))"}, "runAfter": after(prefix + "_Poll")}
    valid = guarded("@and(equals(variables('" + state + "'),'Succeeded'),equals(body('" + prefix +
                    "_Read')?['type'],'LiveResponse'),equals(length(body('" + prefix +
                    "_CompletedCommands')),1),equals(length(body('" + prefix + "_Read')?['commands']),1))",
                    prefix + "_CompletedCommands", prefix + "ActionRejected")
    actions[prefix + "_Check"] = valid
    inside = valid["actions"]
    if not metadata:
        return inside
    inside[prefix + "_Link"] = http("GET",
        "@concat('https://api.security.microsoft.com/api/machineactions/',encodeURIComponent(body('" +
        prefix + "_Post')?['id']),'/GetLiveResponseResultDownloadLink(index=0)')",
        "https://api.securitycenter.microsoft.com")
    link = "body('" + prefix + "_Link')?['value']"
    admitted = guarded("@and(equals(uriScheme(" + link + "),'https'),equals(uriPort(" + link +
                       "),443),contains(parameters('SourceBlobHosts'),toLower(uriHost(" + link +
                       "))),not(contains(first(skip(split(" + link +
                       ",'/'),2)),'@')),not(contains(" + link + ",'#')))",
                       prefix + "_Link", prefix + "SourceRejected")
    inside[prefix + "_Source"] = admitted
    admitted["actions"][prefix + "_Download"] = http("GET", "@" + link, None,
        headers={"Range": "bytes=0-1048576"})
    admitted["actions"][prefix + "_Decode"] = {
        "type": "JavaScriptCode", "inputs": {
            "code": decoder + "\nreturn decodeOscarTranscript(workflowContext.actions['" + prefix + "_Download'].outputs.body);",
            "explicitDependencies": {"actions": [prefix + "_Download"]}},
        "runAfter": after(prefix + "_Download")}
    return admitted["actions"]


def runscript(script, args):
    return [{"type": "RunScript", "params": [{"key": "ScriptName", "value": script},
                                             {"key": "Args", "value": args}]}]


def consumption_blockers(template):
    """Documented static limits, not provider or runtime validation."""
    failures = []
    def walk(actions):
        for name, action in actions.items():
            if action["type"] == "JavaScriptCode":
                size = len(action["inputs"]["code"])
                if size > 1024:
                    failures.append({"action": name, "characters": size, "limit": 1024,
                                     "code": "ConsumptionInlineCodeSizeExceeded"})
            walk(action.get("actions", {}))
            walk(action.get("else", {}).get("actions", {}))
    walk(template["resources"][0]["properties"]["definition"]["actions"])
    return failures


def build(decoder=None):
    template = json.loads((ROOT / "launch-slice.json").read_text())
    decoder = decoder if decoder is not None else (ROOT / "Decode-OscarTranscript.js").read_text(encoding="utf-8")
    checks = (ROOT / "Validate-Metadata.js").read_text()
    template["parameters"].update({
        "IntegrationAccountResourceId": {"type": "string", "defaultValue": ""},
        "SourceBlobHosts": {"type": "array", "defaultValue": []},
        "CopyWorkflowUrl": {"type": "string", "defaultValue": ""},
        "CopyBlobEndpoint": {"type": "string", "defaultValue": ""},
        "CopyContainer": {"type": "string", "defaultValue": "oscar-direct-copy"}
    })
    workflow = template["resources"][0]
    workflow["tags"]["completionBoundary"] = "Transfer and connector acceptance only. Independent hashes and mail delivery not audited."
    template["parameters"].update({
        "MailConnectionResourceId": {"type": "string", "defaultValue": ""},
        "ApprovedRecipient": {"type": "string", "defaultValue": ""},
        "MailSenderVerified": {"type": "bool", "defaultValue": False},
        "MailEnabled": {"type": "bool", "defaultValue": False}
    })
    properties = workflow["properties"]
    properties["integrationAccount"] = "[if(empty(parameters('IntegrationAccountResourceId')), json('null'), createObject('id', parameters('IntegrationAccountResourceId')))]"
    definition = properties["definition"]
    for name in ("SourceBlobHosts", "CopyWorkflowUrl", "CopyBlobEndpoint", "CopyContainer", "IntegrationAccountResourceId"):
        properties["parameters"][name] = {"value": "[parameters('" + name + "')]"}
        definition["parameters"][name] = {"type": "Array" if name == "SourceBlobHosts" else "String"}
    properties["parameters"]["$connections"] = {"value": {"office365": {
        "connectionId": "[parameters('MailConnectionResourceId')]",
        "connectionName": "[last(split(parameters('MailConnectionResourceId'), '/'))]",
        "id": "[subscriptionResourceId('Microsoft.Web/locations/managedApis', parameters('Location'), 'office365')]"}}}
    definition["parameters"]["$connections"] = {"type": "Object", "defaultValue": {}}
    for name in ("ApprovedRecipient", "MailEnabled", "MailSenderVerified"):
        properties["parameters"][name] = {"value": "[parameters('" + name + "')]"}
        definition["parameters"][name] = {"type": "String" if name == "ApprovedRecipient" else "Bool"}
    variables = definition["actions"]["Initialize_state"]["inputs"]["variables"]
    variables += [{"name": prefix + "State", "type": "string", "value": "Pending"} for prefix in ("Status", "Stage", "Chunk")]
    variables += [{"name": "Manifest", "type": "object", "value": {}},
                  {"name": "StatusPoll", "type": "integer", "value": 0}]
    admission = definition["actions"]["Validate_admission"]
    admission["expression"] = admission["expression"][:-1] + ",not(empty(parameters('CopyWorkflowUrl'))),not(empty(parameters('SourceBlobHosts'))),not(empty(parameters('IntegrationAccountResourceId'))),parameters('MailEnabled'),parameters('MailSenderVerified'),not(empty(parameters('ApprovedRecipient'))),not(empty(parameters('$connections')?['office365']?['connectionId'])),equals(uriScheme(parameters('CopyWorkflowUrl')),'https'),equals(uriScheme(parameters('CopyBlobEndpoint')),'https'))"
    launch = admission["actions"]["Pinned_device"]["actions"]["Validate_launch_result"]["actions"]
    launch.clear()
    status_actions = {}
    launch["Poll_collection"] = {
        "type": "Until", "expression": "@equals(variables('Manifest')?['collectionState'],'Collected')",
        "limit": {"count": 60, "timeout": "PT2H"}, "actions": status_actions, "runAfter": {}}
    status_actions["Collection_delay"] = {"type": "Wait", "inputs": {"interval": {"count": 30, "unit": "Second"}}, "runAfter": {}}
    status_actions["Increment_status_poll"] = {"type": "IncrementVariable", "inputs": {"name": "StatusPoll", "value": 1},
                                              "runAfter": after("Collection_delay")}
    status_leaf = add_lr(status_actions, "Status", runscript("Invoke-OscarLR.ps1",
        "@concat('-Action Status -JobId ',body('Admission_schema')?['jobId'])"),
        "Increment_status_poll",
        "'/status/',body('Admission_schema')?['jobId'],'/',string(variables('StatusPoll')),'.json'", True, decoder)
    status_leaf["Validate_status"] = {"type": "JavaScriptCode", "inputs": {
        "code": checks + "\nreturn validateOscarStatus(workflowContext.actions['Status_Decode'].outputs,workflowContext.trigger.outputs.body.jobId,workflowContext.actions['Read_device'].outputs.body.computerDnsName);",
        "explicitDependencies": {"actions": ["Status_Decode", "Read_device"], "includeTrigger": True}},
        "runAfter": after("Status_Decode")}
    status_leaf["Save_manifest"] = {"type": "SetVariable", "inputs": {"name": "Manifest", "value": "@outputs('Validate_status')"},
                                     "runAfter": after("Validate_status")}
    launch["Require_collection_complete"] = guarded("@equals(variables('Manifest')?['collectionState'],'Collected')",
                                                     "Poll_collection", "CollectionNotComplete")
    completed = launch["Require_collection_complete"]["actions"]
    completed["Originals"] = {"type": "Foreach", "foreach": "@range(1,length(variables('Manifest')?['artifacts']))",
                              "operationOptions": "Sequential", "runAfter": {}, "actions": {}}
    parts = completed["Originals"]["actions"]
    stage_leaf = add_lr(parts, "Stage", runscript("Split-OscarJobTransfer.ps1",
        "@concat('-JobId ',body('Admission_schema')?['jobId'],' -Part ',string(items('Originals')),' -Remediate')"), None,
        "'/stage/',body('Admission_schema')?['jobId'],'/',string(items('Originals')),'.json'", True, decoder)
    stage_leaf["Stage_context"] = {"type": "Compose", "inputs": {
        "original": "@variables('Manifest')?['artifacts'][sub(items('Originals'),1)]", "part": "@items('Originals')"},
        "runAfter": after("Stage_Decode")}
    stage_leaf["Validate_stage"] = {"type": "JavaScriptCode", "inputs": {
        "code": checks + "\nvar c=workflowContext.actions['Stage_context'].outputs;return validateOscarStage(workflowContext.actions['Stage_Decode'].outputs,c.original,workflowContext.trigger.outputs.body.jobId,workflowContext.actions['Read_device'].outputs.body.computerDnsName,c.part);",
        "explicitDependencies": {"actions": ["Stage_context", "Stage_Decode", "Read_device"], "includeTrigger": True}},
        "runAfter": after("Stage_context")}
    stage_leaf["Chunks"] = {"type": "Foreach", "foreach": "@outputs('Validate_stage')?['chunks']",
                            "operationOptions": "Sequential", "runAfter": after("Validate_stage"), "actions": {}}
    chunks = stage_leaf["Chunks"]["actions"]
    chunk_leaf = add_lr(chunks, "Chunk", [{"type": "GetFile", "params": [
        {"key": "Path", "value": "@items('Chunks')?['localPath']"}]}], None,
        "'/getfile/',body('Admission_schema')?['jobId'],'/',string(items('Originals')),'/',string(items('Chunks')?['index']),'.json'")
    chunk_leaf["Copy_transport"] = http("POST", "@parameters('CopyWorkflowUrl')",
        "https://management.core.windows.net/", body={"actionId": "@body('Chunk_Post')?['id']", "commandIndex": 0})
    chunk_leaf["Validate_copy"] = guarded(
        "@and(equals(body('Copy_transport')?['status'],'transport-copy-complete'),equals(body('Copy_transport')?['actionId'],body('Chunk_Post')?['id']),equals(body('Copy_transport')?['commandIndex'],0),equals(body('Copy_transport')?['originalIntegrityVerified'],false),equals(body('Copy_transport')?['blobUri'],concat(parameters('CopyBlobEndpoint'),parameters('CopyContainer'),'/',body('Chunk_Post')?['id'],'/0.mde-download')),greater(body('Copy_transport')?['transportBytes'],0))",
        "Copy_transport", "CopyReceiptRejected")
    chunk_leaf["Validate_copy"]["actions"]["Save_copy_receipt"] = receipt(
        "'/copies/',body('Admission_schema')?['jobId'],'/',string(items('Originals')),'/',string(items('Chunks')?['index']),'.json'",
        {"jobId": "@body('Admission_schema')?['jobId']", "original": "@outputs('Stage_context')?['original']",
         "chunk": "@items('Chunks')", "copy": "@body('Copy_transport')",
         "endpointOriginalHashVerified": True, "independentOriginalHashVerified": False}, None)
    completed["Mail_gate"] = guarded("@and(parameters('MailEnabled'),parameters('MailSenderVerified'),not(empty(parameters('ApprovedRecipient'))))",
                                      "Originals", "NotificationNotConfigured")
    mail = completed["Mail_gate"]["actions"]
    mail["Send_completion"] = {"type": "ApiConnection", "inputs": {
        "host": {"connection": {"name": "@parameters('$connections')['office365']['connectionId']"}},
        "method": "post", "path": "/v2/Mail",
        "body": {"To": "@parameters('ApprovedRecipient')",
                 "Subject": "@concat('Oscar private transport complete [',body('Admission_schema')?['jobId'],']')",
                 "Body": "@concat('<p>Oscar job ',body('Admission_schema')?['jobId'],' on ',parameters('ExpectedComputerName'),': all manifest chunks returned successful private copy receipts.</p><p>Endpoint original hashes and staging hashes were checked. Independent decoded original hash audit has NOT been performed. This notification is not proof of mail delivery or archive content validation.</p><p>Use your approved analyst identity to read the private admission container copies/',body('Admission_schema')?['jobId'],'/ receipts. Private object links are also recorded by the existing copy workflow on the configured incident.</p><p>Original endpoint evidence remains preserved. No automatic deletion is configured.</p>')",
                 "Importance": "Normal"},
        "retryPolicy": {"type": "none"}}, "runAfter": {}, "runtimeConfiguration": copy.deepcopy(SECURE)}
    mail["Mail_uncertain"] = stop("NeedsReconciliation", "Mail submission failed or timed out. Do not automatically resend or redispatch.")
    mail["Mail_uncertain"]["runAfter"] = {"Send_completion": ["Failed", "TimedOut"]}
    mail["Record_mail_acceptance"] = receipt(
        "'/notification/',body('Admission_schema')?['jobId'],'.json'",
        {"jobId": "@body('Admission_schema')?['jobId']", "state": "ConnectorAccepted",
         "delivered": False, "independentOriginalHashVerified": False,
         "runId": "@workflow().run.name"}, "Send_completion")
    mail["Finish_acceptance_only"] = {"type": "Terminate", "inputs": {"runStatus": "Succeeded"},
                                      "runAfter": after("Record_mail_acceptance")}

    # Terminate is not supported inside Foreach or Until. A deliberate ParseJson
    # schema mismatch is the failure gate within loops; failed loop prevents mail.
    def flatten_generated_guards(actions):
        # Keep the original three admission/launch branches. Flatten generated
        # guards into explicit schema gates so nested sequential loops stay below
        # the Consumption action nesting limit. A failed gate skips its children.
        original = {"Validate_admission", "Pinned_device", "Validate_launch_result"}
        output = {}
        for name, action in actions.items():
            action["actions"] = flatten_generated_guards(action["actions"]) if "actions" in action else {}
            if not action["actions"]:
                action.pop("actions", None)
            if "else" in action:
                action["else"]["actions"] = flatten_generated_guards(action["else"]["actions"])
            if action["type"] == "If" and name not in original:
                children = action.get("actions", {})
                output[name] = {"type": "ParseJson", "inputs": {
                    "content": {"accepted": action["expression"], "gate": name},
                    "schema": {"type": "object", "required": ["accepted"],
                               "properties": {"accepted": {"type": "boolean", "enum": [True]}}}},
                    "runAfter": action["runAfter"]}
                for child_name, child in children.items():
                    if not child["runAfter"]:
                        child["runAfter"] = after(name)
                    output[child_name] = child
            else:
                output[name] = action
        return output
    definition["actions"] = flatten_generated_guards(definition["actions"])

    def lower_loop_failures(actions, in_loop=False):
        for action in actions.values():
            if in_loop and action["type"] == "Terminate":
                error = action["inputs"]["runError"]
                action["type"] = "ParseJson"
                action["inputs"] = {"content": error, "schema": {
                    "type": "object", "required": ["_deliberately_missing_failure_gate"]}}
            nested_loop = in_loop or action["type"] in ("Foreach", "Until")
            lower_loop_failures(action.get("actions", {}), nested_loop)
            lower_loop_failures(action.get("else", {}).get("actions", {}), nested_loop)
    lower_loop_failures(definition["actions"])
    # This candidate exceeds the documented Consumption inline code limit.
    # Preserve the implementation for local tests, but refuse endpoint admission
    # even if someone changes Disabled to Enabled without resolving this blocker.
    definition["actions"]["Validate_admission"]["expression"] = (
        "@and(false," + definition["actions"]["Validate_admission"]["expression"][1:] + ")")
    template["metadata"] = {
        "preparationStatus": "Blocked_NotDeployable",
        "blockers": consumption_blockers(template),
        "source": "https://learn.microsoft.com/en-us/azure/logic-apps/logic-apps-limits-and-config#inline-code-action-limits",
        "admissionInhibited": True}
    return template


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--decoder", type=Path)
    parser.add_argument("--check-consumption", action="store_true")
    args = parser.parse_args()
    source = args.decoder.read_text(encoding="utf-8") if args.decoder else None
    candidate = build(source)
    if args.check_consumption:
        print(json.dumps({"deployable": False, "blockers": consumption_blockers(candidate)}))
        raise SystemExit(2)
    (ROOT / "azuredeploy.json").write_text(json.dumps(candidate, indent=2) + "\n", encoding="utf-8")
    print("Saved blocked Disabled local candidate. Admission inhibited. Run --check-consumption for exact limits.")
