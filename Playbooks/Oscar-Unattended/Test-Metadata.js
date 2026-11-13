"use strict";
const fs = require("node:fs");
const vm = require("node:vm");
const zlib = require("node:zlib");
const assert = require("node:assert/strict");
const path = require("node:path");
const root = __dirname;
const context = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(root, "Validate-Metadata.js"), "utf8"), context);
let checks = 0;
const job = "a".repeat(32);
const device = "SYNTHETIC";
const original = {
    name: "irrtOscarUpload_CASE_SYNTHETIC_2_" + "A".repeat(40) + ".7z.001",
    lengthBytes: 134217729, sha256: "B".repeat(64)
};
original.localPath = "C:\\ProgramData\\OscarLR\\" + job + "\\collected\\" + original.name;
const manifest = {jobId: job, device, mode: "Real", collectionState: "Collected",
    rootProcessExitCode: 0, lrRetrievalEligible: true, partialFiles: [], artifacts: [original]};
const stage = {jobId: job, device, part: 1, state: "ChunksStaged",
    originalName: original.name, originalLengthBytes: original.lengthBytes,
    originalSha256: original.sha256, originalHashVerified: true, chunks: [0,1].map(index => ({
        index, offsetBytes: index * 134217728, lengthBytes: index ? 1 : 134217728,
        sha256: "C".repeat(64),
        localPath: "C:\\ProgramData\\OscarLR\\" + job + "\\transport128\\part001.chunk00" + index + ".bin"
    }))};
function clone(value) { return JSON.parse(JSON.stringify(value)); }
function call(name, args) {
    context.args = args;
    return JSON.parse(JSON.stringify(vm.runInContext(name + ".apply(null,args)", context)));
}
function validStatus(value) { call("validateOscarStatus", [value, job, device]); checks++; }
function badStatus(change) {
    const value = clone(manifest); change(value);
    assert.throws(() => call("validateOscarStatus", [value, job, device])); checks++;
}
function badStage(change) {
    const value = clone(stage); change(value);
    assert.throws(() => call("validateOscarStage", [value, original, job, device, 1])); checks++;
}
validStatus(manifest);
validStatus({...manifest, collectionState: "Running"});
call("validateOscarStage", [stage, original, job, device, 1]); checks++;
for (const state of ["Failed", "Partial", "TimedOut", "Cancelled", "Unknown"]) badStatus(v => v.collectionState = state);
badStatus(v => v.jobId = "b".repeat(32));
badStatus(v => v.device = "other");
badStatus(v => v.mode = "Mock");
badStatus(v => v.rootProcessExitCode = 1);
badStatus(v => v.partialFiles.push("partial"));
badStatus(v => v.lrRetrievalEligible = false);
badStatus(v => v.artifacts = []);
badStatus(v => v.artifacts[0].lengthBytes = 2147483649);
badStatus(v => v.artifacts[0].lengthBytes = 1.5);
badStatus(v => v.artifacts[0].sha256 = "no");
badStatus(v => v.artifacts[0].localPath = "C:\\other");
badStatus(v => v.artifacts[0].name = "../wrong.7z.001");
badStatus(v => v.artifacts.push(clone(v.artifacts[0])));
const second = clone(original);
second.name = original.name.replace("A".repeat(40), "D".repeat(40)).replace(".001", ".002");
second.localPath = original.localPath.replace(original.name, second.name);
validStatus({...manifest, artifacts: [original, second]});
badStatus(v => {v.artifacts.push(second); v.artifacts[1] = {...second, name: second.name.replace("CASE", "OTHER")};});
for (const change of [
    v => v.jobId = "b".repeat(32), v => v.device = "other", v => v.part = 2,
    v => v.state = "InspectionOnly", v => v.originalHashVerified = false,
    v => v.originalName = "other", v => v.originalLengthBytes++,
    v => v.originalSha256 = "D".repeat(64), v => v.chunks.pop(),
    v => v.chunks[0].index = 1, v => v.chunks[1].offsetBytes = 0,
    v => v.chunks[0].lengthBytes++, v => v.chunks[0].sha256 = "no",
    v => v.chunks[0].localPath = "C:\\other", v => v.chunks.reverse()
]) badStage(change);

// Execute the actual generated inline action code with workflowContext result
// objects as described by actions(). This is local context emulation, not an
// Azure runtime test. It exercises gzip -> wrapper -> metadata contract wiring.
const template = JSON.parse(fs.readFileSync(path.join(root, "azuredeploy.json"), "utf8"));
const actions = {};
function flatten(values) {
    for (const [name, action] of Object.entries(values)) {
        actions[name] = action; flatten(action.actions || {}); flatten((action.else || {}).actions || {});
    }
}
flatten(template.resources[0].properties.definition.actions);
function wrapped(value) {
    const wrapper = {exit_code: 0, script_errors: "", script_output: "banner\n" + JSON.stringify(value) + "\nend"};
    return {$content: zlib.gzipSync(JSON.stringify(wrapper)).toString("base64"), "$content-type": "application/octet-stream"};
}
function runInline(name, workflowContext) {
    return vm.runInNewContext("(function(){ " + actions[name].inputs.code + " })()",
        {workflowContext}, {timeout: 5000});
}
const workflowContext = {trigger: {outputs: {body: {jobId: job}}}, actions: {
    Read_device: {outputs: {body: {computerDnsName: device}}},
    Status_Download: {outputs: {body: wrapped(manifest)}},
    Stage_Download: {outputs: {body: wrapped(stage)}},
    Stage_context: {outputs: {original, part: 1}}
}};
workflowContext.actions.Status_Decode = {outputs: runInline("Status_Decode", workflowContext)};
assert.equal(runInline("Validate_status", workflowContext).artifacts[0].name, original.name); checks++;
workflowContext.actions.Stage_Decode = {outputs: runInline("Stage_Decode", workflowContext)};
assert.equal(runInline("Validate_stage", workflowContext).chunks.length, 2); checks++;
workflowContext.actions.Status_Download.outputs.body = wrapped({...manifest, jobId: "b".repeat(32)});
workflowContext.actions.Status_Decode.outputs = runInline("Status_Decode", workflowContext);
assert.throws(() => runInline("Validate_status", workflowContext), /IdentityRejected/); checks++;
console.log("Metadata and generated inline integration checks passed: " + checks + ". No cloud actions.");
