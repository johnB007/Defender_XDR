"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const path = require("node:path");
const core = require("./hash-validator.js");
const source = fs.readFileSync(path.join(__dirname, "hash-validator.js"), "utf8");
const A = "a".repeat(40), B = "b".repeat(40), C = "c".repeat(64), ORIGIN = core.ORIGIN;
const fixtureUrl = hash => ORIGIN + "/synthetic/files/" + hash;
const file = hash => ({ [hash.length === 40 ? "sha1" : "sha256"]: hash,
  determinationType: "Unknown", determinationValue: "Synthetic only", size: 0 });

test("CSV BOM, CRLF, escaped quotes, comma, multiline, original spelling", () => {
  const rows = core.parseCsv('\uFEFFIndicator Value,Indicator Type,Notes\r\n"  ' + A.toUpperCase() +
    '  ",SHA-1,"comma, quote "" and\r\nnew line"\r\n' + C + ',FileSha256,test\r\n');
  assert.equal(rows.length, 2);
  assert.equal(rows[0].value, "  " + A.toUpperCase() + "  ");
  assert.equal(rows[0].hash, A);
  assert.equal(rows[0].type, "FileSha1");
  assert.equal(rows[1].type, "FileSha256");
});
test("CSV rejects malformed and ambiguous inputs", () => {
  for (const text of ["", "Hash,hash\nx,y", "Hash,Value\nx,y", "Hash,\nx,y",
    'Hash\n"unclosed', 'Hash\n"x"junk', 'Hash\nx"y', "Hash,Type\nx", "Hash\nx,y",
    "Notes\nx", "Hash,Type,IndicatorType\nx,y,z", "Hash\n"]) {
    assert.throws(() => core.parseCsv(text), undefined, text);
  }
});
test("CSV aliases and type aliases match conservatively", () => {
  for (const header of ["Indicator Value", "IndicatorValue", "Value", "Hash", "Indicator", "SHA1", "SHA-1", "Sha256", "SHA-256", "MD5"]) {
    assert.equal(core.parseCsv(header + "\n" + A)[0].hash, A);
  }
  for (const type of ["FileSha1", "sha1", "SHA-1", "SHA_1"]) assert.equal(core.classify(A, type).status, "");
  assert.equal(core.classify(A, "FileSha256").status, "InvalidInput");
  assert.equal(core.classify("0".repeat(32), "MD5").status, "Unsupported");
  assert.equal(core.classify("no hash").status, "InvalidInput");
  for (const type of ["URL", "Domain", "DomainName", "IP", "IpAddress", "IPv4", "IPv6"]) {
    assert.equal(core.classify("synthetic.invalid", type).status, "NotEvaluated");
  }
  assert.equal(core.classify("https://example.invalid/path").status, "NotEvaluated");
});
test("URL templates replace only complete hash slots and retain fixed parameters", () => {
  const raw = fixtureUrl(A.toUpperCase()) + "?tenantId=00000000-0000-0000-0000-000000000000&locale=en-US&version=1";
  const template = core.endpoint(raw, A);
  const result = core.lookupUrl(template, B);
  assert.equal(new URL(result).pathname, "/synthetic/files/" + B);
  assert.equal(new URL(result).search, new URL(raw).search);
  const query = core.endpoint(ORIGIN + "/synthetic/file?hash=" + A, A);
  assert.equal(core.lookupUrl(query, B), ORIGIN + "/synthetic/file?hash=" + B);
  assert.throws(() => core.lookupUrl(template, C));
});
test("URL policy rejects credentials, secret parameters, redirects, static files and opaque paths", () => {
  for (const url of [
    "http://security.apps.mil/synthetic/" + A,
    "https://security.apps.mil.evil.invalid/synthetic/" + A,
    "https://api-gov.securitycenter.microsoft.us/api/files/" + A,
    "https://user:pass@security.apps.mil/synthetic/" + A,
    fixtureUrl(A) + "#fragment", fixtureUrl(A) + "?access_token=secret",
    fixtureUrl(A) + "?Authorization=Bearer", fixtureUrl(A) + "?sig=secret",
    fixtureUrl(A) + "?x=opaque", fixtureUrl(A) + "?hash=" + A + "&HASH=" + A,
    fixtureUrl(A) + "?returnUrl=https://example.invalid",
    ORIGIN + "/auth/" + A, ORIGIN + "/export/" + A,
    ORIGIN + "/static/" + A + ".json", ORIGIN + "/synthetic/prefix" + A,
    ORIGIN + "/synthetic/%2f/" + A, ORIGIN + "/synthetic/eyJabcdef.abc.xyz/" + A,
    ORIGIN + "/synthetic/" + A + "?hash=" + B, fixtureUrl(A) + "?version=secret"
  ]) assert.throws(() => core.endpoint(url, A), undefined, url);
});
test("strict identity and recognized intelligence required, wrapper and generic JSON rejected", () => {
  const result = core.recognize({ ...file(A), isPeFile: false, isValidCertificate: false }, A);
  assert.equal(result.Size, 0); assert.equal(result.IsValidCertificate, false);
  assert.equal(result.Issuer, ""); assert.equal(result.Signer, "");
  assert.equal(result.MalwareSignature, "Synthetic only");
  for (const data of [null, [], { sha1: A }, { value: file(A) }, file(B),
    { ...file(A), determinationType: null }, { ...file(A), isValidCertificate: "false" },
    { ...file(A), size: -1 }, { ...file(A), sha256: "wrong" }, { ...file(A), signer: {} }]) {
    assert.throws(() => core.recognize(data, A));
  }
});
test("report quotes and spreadsheet formula escapes all exported values", () => {
  for (const value of ["=1+1", " +cmd", "@x", "-1", "\tcmd", "\ncmd"]) {
    assert.equal(core.csvCell(value).startsWith("\"'"), true);
  }
  assert.equal(core.csvCell('a,"b"\r\nc'), '"a,""b""\r\nc"');
  const csv = core.reportCsv([{ IndicatorValue: "=unsafe", IsValidCertificate: false, Size: 0 }]);
  assert.ok(csv.startsWith("\uFEFF"));
  assert.ok(csv.includes("\"'="));
  assert.ok(csv.includes('"false"'));
  assert.ok(csv.includes('"0"'));
});
test("enriched report preserves every source column and resolves name collisions", () => {
  const rows = core.parseCsv("Hash,Action,Notes,LookupStatus,MDE_LookupStatus\n" + A + ',Block,"original, notes",original,also original');
  const csv = core.reportCsv([{ LookupStatus: "Found", InputDuplicate: false }], rows);
  assert.ok(csv.includes('"Hash","Action","Notes","LookupStatus","MDE_LookupStatus"'));
  assert.ok(csv.includes('"MDE_MDE_LookupStatus"'));
  assert.ok(csv.includes('"Block","original, notes","original","also original"'));
  assert.ok(csv.includes('"Found"'));
});
test("bounded retry delays honor seconds and dates and fail on excessive or malformed values", () => {
  assert.equal(core.retryDelay(null, 0, 0), 2500);
  assert.equal(core.retryDelay("10", 0, 0), 10000);
  assert.equal(core.retryDelay("Thu, 01 Jan 1970 00:01:00 GMT", 0, 0), 60000);
  assert.equal(core.retryDelay("0", 3, 0), 20000);
  assert.throws(() => core.retryDelay("121", 0, 0));
  assert.throws(() => core.retryDelay("not a delay", 0, 0));
});

// Minimal deterministic DOM and clock for exercising the actual snippet.
// No network, installed packages, browser credentials, or tenant data are used.
class Element {
  constructor(tag, doc) {
    this.tagName = tag; this.doc = doc; this.children = []; this.listeners = {};
    this.style = {}; this.value = ""; this.checked = false; this.files = [];
    this.disabled = false; this.connected = false;
  }
  appendChild(e) { e.parent = this; e.connected = true; this.children.push(e); return e; }
  attachShadow() { this.shadowRoot = new Element("shadow", this.doc); return this.shadowRoot; }
  setAttribute() {}
  addEventListener(name, fn) { (this.listeners[name] ||= []).push(fn); }
  remove() { this.connected = false; if (this.parent) this.parent.children = this.parent.children.filter(e => e !== this); }
  get isConnected() { return this.connected; }
  click() {
    if (this.tagName === "a") this.doc.downloads.push(this.href);
    if (!this.disabled) void this.emit("click");
  }
  async emit(name) { for (const fn of this.listeners[name] || []) await fn({ target: this }); }
}
function harness(origin = ORIGIN) {
  const timers = new Map(), calls = [], replies = [], blobs = new Map();
  let now = 0, timerId = 0, blobId = 0;
  const document = { downloads: [], createElement(tag) { return new Element(tag, this); } };
  document.documentElement = new Element("html", document);
  const find = (e, id) => e.id === id ? e :
    e.shadowRoot && find(e.shadowRoot, id) || e.children.map(c => find(c, id)).find(Boolean);
  document.getElementById = id => find(document.documentElement, id);
  class LocalURL extends URL {}
  LocalURL.createObjectURL = blob => { const url = "blob:synthetic/" + (++blobId); blobs.set(url, blob); return url; };
  LocalURL.revokeObjectURL = () => {};
  const window = {
    addEventListener() {}, removeEventListener() {},
    async fetch(url, options) {
      calls.push({ url, options, start: now });
      const reply = replies.shift();
      if (!reply) throw new Error("Missing synthetic response");
      if (reply.hang) return new Promise((resolve, reject) =>
        options.signal.addEventListener("abort", () => reject(new TypeError("Synthetic abort")), { once: true }));
      if (reply.transport) throw new TypeError("Synthetic transport failure");
      const response = new Response(reply.body ?? JSON.stringify(reply.data ?? file(new URL(url).pathname.split("/").pop())), {
        status: reply.status ?? 200, headers: { "content-type": "application/json", ...reply.headers }
      });
      Object.defineProperty(response, "url", { value: reply.url ?? url });
      Object.defineProperty(response, "redirected", { value: reply.redirected ?? false });
      return response;
    }
  };
  window.top = window;
  const context = vm.createContext({
    window, location: { origin }, document, URL: LocalURL, Blob, TextDecoder, TextEncoder, Uint8Array,
    AbortController, TypeError, performance: { now: () => now },
    MutationObserver: class { observe() {} disconnect() {} },
    setTimeout(fn, delay) { const id = ++timerId; timers.set(id, { fn, at: now + delay }); return id; },
    clearTimeout(id) { timers.delete(id); }
  });
  vm.runInContext(source, context);
  async function pump(until) {
    for (let i = 0; i < 300; i++) {
      await new Promise(resolve => setImmediate(resolve));
      if (until()) return;
      const next = [...timers.entries()].sort((a, b) => a[1].at - b[1].at)[0];
      if (next) { timers.delete(next[0]); now = next[1].at; next[1].fn(); }
    }
    throw new Error("Synthetic flow did not settle");
  }
  const get = id => document.getElementById(id);
  async function load(csv) {
    get("csv-file").files = [{ size: Buffer.byteLength(csv), text: async () => csv }];
    await get("csv-file").emit("change");
    get("identity-confirm").checked = true;
    await get("identity-confirm").emit("change");
  }
  async function probe(hash = A, reply = {}) {
    get("sample-hash").value = hash; get("observed-url").value = origin + "/synthetic/files/" + hash;
    get("observed-confirm").checked = true; replies.push(reply);
    await get("probe").click();
    await pump(() => !get("probe").disabled);
  }
  async function run() { await get("run").click(); await pump(() => !get("stop").disabled === false); }
  async function csv() {
    await get("download").click();
    return blobs.get(document.downloads.at(-1)).text();
  }
  return { get, load, probe, run, pump, csv, calls, replies, document, blobs, context };
}
test("snippet rejects wrong host without creating a panel or network call", () => {
  assert.throws(() => harness("https://example.invalid"), /top level/);
});
test("local CDP bridge loads CSV, exposes only report state, and preserves input data", async () => {
  const h = harness();
  const bridge = h.get("mde-local-hash-validator").mdeLocalBridge;
  const input = "Hash,Action,Notes\n" + A + ',Block,"original, content"\n' + A + ",Block,repeated";
  assert.equal(bridge.loadCsv(input), 2);
  assert.equal(bridge.state().rows, 2);
  assert.equal(bridge.state().busy, false);
  assert.deepEqual(Object.keys(bridge).sort(), ["approveExplorer", "completeExplorer", "confirmIdentityFromController", "csv", "firstSupportedHash",
    "hasSupportedHash", "loadCsv", "recordStopReason", "setExplorerMode", "state", "stop", "validateExplorer"]);
  const initial = bridge.csv();
  assert.ok(initial.includes('"Block","original, content"'));
  assert.ok(initial.includes('"InputDuplicate"'));
  assert.ok(initial.includes('"true","1"'));
  assert.ok(initial.includes('"NotProcessed"'));
  assert.equal(h.calls.length, 0);
  assert.equal(bridge.stop(), true);
});
test("CSV bootstrap chooses first validated hash and never asks for another value", async () => {
  const h = harness();
  await h.load("Indicator Value,Indicator Type\n" + "0".repeat(32) + ",MD5\n" + C + ",FileSha1\n  " +
    A.toUpperCase() + "  ,SHA1\n" + C + ",SHA256");
  const choice = h.get("mde-local-hash-validator").mdeLocalBridge.firstSupportedHash();
  assert.equal(choice.hash, A);
  assert.equal(choice.type, "FileSha1");
  assert.equal(choice.row, 3);
  assert.equal(h.calls.length, 0);
});
test("CSV bootstrap returns null when no valid supported hash is eligible", async () => {
  const h = harness();
  await h.load("Indicator Value,Indicator Type\n" + "0".repeat(32) + ",MD5\n" + C +
    ",FileSha1\nhttps://example.invalid,URL\nnot-a-hash,SHA256");
  assert.equal(h.get("mde-local-hash-validator").mdeLocalBridge.firstSupportedHash(), null);
  assert.equal(h.calls.length, 0);
});
test("standalone identity is initially unconfirmed; controller reflection does not approve API replay", () => {
  const h = harness();
  const bridge = h.get("mde-local-hash-validator").mdeLocalBridge;
  bridge.loadCsv("Hash\n" + A);
  bridge.setExplorerMode();
  assert.equal(bridge.state().identityConfirmed, false);
  assert.throws(() => bridge.approveExplorer());
  assert.equal(h.get("run").disabled, true);
  assert.equal(bridge.confirmIdentityFromController(), true);
  assert.equal(bridge.state().identityConfirmed, true);
  assert.equal(h.get("identity-confirm").checked, true);
  bridge.setExplorerMode();
  assert.equal(bridge.state().identityConfirmed, true);
  assert.equal(h.get("run").disabled, true);
  assert.equal(h.calls.length, 0);
});
test("fatal setup stop annotates pending rows without inventing file results", () => {
  const h = harness();
  const bridge = h.get("mde-local-hash-validator").mdeLocalBridge;
  bridge.loadCsv("Indicator Value,Indicator Type\n" + A + ",FileSha1\n" + C + ",FileSha256\n" + "0".repeat(32) + ",MD5");
  assert.equal(bridge.recordStopReason("ExplorerSetup", "IdentityNotConfirmed"), 2);
  const csv = bridge.csv();
  assert.equal((csv.match(/Stopped before lookup/g) || []).length, 2);
  assert.ok(csv.includes("Stage=ExplorerSetup; Category=IdentityNotConfirmed"));
  assert.equal((csv.match(/"NotProcessed"/g) || []).length, 2);
  assert.ok(csv.includes('"Unsupported"'));
  assert.throws(() => bridge.recordStopReason("https://example.invalid", "raw exception"));
  assert.equal(h.calls.length, 0);
});
test("commercial portal only adopts URLs from its own selected origin", async () => {
  const h = harness("https://security.microsoft.com");
  await h.load("Hash\n" + A);
  await h.probe();
  assert.equal(h.get("run").disabled, false);
  h.replies.push({});
  await h.run();
  assert.ok(h.calls.every(c => new URL(c.url).origin === "https://security.microsoft.com"));
  assert.throws(() => core.endpoint(fixtureUrl(A), A, "https://security.microsoft.com"));
});
test("actual snippet CSV and probe gating, two algorithms, duplicate reuse, report mapping", async () => {
  const h = harness();
  assert.equal(h.get("run").disabled, true);
  await h.load("Indicator Value,Indicator Type\n" + A + ",SHA1\n" + A.toUpperCase() + ",SHA1\n" +
    C + ",SHA256\n" + "0".repeat(32) + ",MD5\nhttps://example.invalid,URL");
  assert.equal(h.calls.length, 0); assert.equal(h.get("run").disabled, true);
  await h.probe(A);
  await h.probe(C);
  h.replies.push({ data: { ...file(A), isValidCertificate: false, issuer: "Synthetic issuer" } }, { data: file(C) });
  await h.run();
  assert.equal(h.calls.length, 4);
  for (let i = 1; i < h.calls.length; i++) assert.ok(h.calls[i].start - h.calls[i - 1].start >= 2500);
  for (const call of h.calls) {
    assert.equal(call.options.credentials, "same-origin");
    assert.equal(call.options.redirect, "error");
    assert.equal(call.options.method, "GET");
    assert.equal(call.options.headers, undefined);
  }
  const csv = await h.csv();
  assert.ok(csv.includes('"Synthetic issuer"'));
  assert.ok(csv.includes('"false"'));
  assert.ok(csv.includes(A.toUpperCase()));
  assert.ok(csv.includes('"Unsupported"'));
  assert.ok(csv.includes('"NotEvaluated"'));
  assert.equal(h.get("observed-url").value, "");
});
test("unprobed algorithm is retained without a request", async () => {
  const h = harness();
  await h.load("Hash\n" + A + "\n" + C);
  await h.probe();
  h.replies.push({});
  await h.run();
  assert.equal(h.calls.length, 2);
  assert.ok((await h.csv()).includes('"NotProbed"'));
});
for (const [label, response, status] of [
  ["wrong hash", { data: file(B) }, "ResponseMismatch"],
  ["unrecognized wrapper", { data: { value: file(A) } }, "ResponseMismatch"],
  ["401", { status: 401 }, "Unauthorized"],
  ["403", { status: 403 }, "Forbidden"],
  ["login HTML", { headers: { "content-type": "text/html" }, body: "<html>Sign in</html>" }, "ResponseMismatch"],
  ["redirect", { redirected: true, url: ORIGIN + "/signin" }, "ResponseMismatch"],
  ["oversize body", { body: " ".repeat(core.MAX_BYTES + 1) }, "ResponseMismatch"],
  ["excess Retry After", { status: 429, headers: { "retry-after": "121" } }, "RateLimited"]
]) {
  test("bulk stops on " + label + " and downloads partial rows", async () => {
    const h = harness();
    await h.load("Hash\n" + A + "\n" + B);
    await h.probe();
    h.replies.push(response);
    await h.run();
    assert.equal(h.calls.length, 2);
    assert.ok(h.document.downloads.length >= 1);
    const csv = await h.csv();
    assert.ok(csv.includes('"' + status + '"'));
    assert.ok(csv.includes('"NotProcessed"'));
    assert.equal(h.get("run").disabled, true);
  });
}
test("failed probe never enables bulk", async () => {
  const h = harness();
  await h.load("Hash\n" + A);
  await h.probe(A, { data: { sha1: A } });
  assert.equal(h.get("run").disabled, true);
  assert.equal(h.calls.length, 1);
});
test("429 and 5xx retry sequentially and honor Retry After, then Found", async () => {
  const h = harness();
  await h.load("Hash\n" + A);
  await h.probe();
  h.replies.push({ status: 429, headers: { "retry-after": "10" } }, { status: 503 }, {});
  await h.run();
  assert.equal(h.calls.length, 4);
  assert.ok(h.calls[2].start - h.calls[1].start >= 10000);
  assert.ok(h.calls[3].start - h.calls[2].start >= 5000);
  assert.ok((await h.csv()).includes('"Found"'));
});
test("transient transport retry bound is four total attempts", async () => {
  const h = harness();
  await h.load("Hash\n" + A);
  await h.probe();
  h.replies.push(...Array.from({ length: 4 }, () => ({ transport: true })));
  await h.run();
  assert.equal(h.calls.length, 5);
  assert.ok((await h.csv()).includes('"RequestFailed"'));
});
test("404 is NotFound, never a clean verdict, duplicates avoid extra requests", async () => {
  const h = harness();
  await h.load("Hash\n" + A + "\n" + A);
  await h.probe();
  h.replies.push({ status: 404 });
  await h.run();
  assert.equal(h.calls.length, 2);
  const csv = await h.csv();
  assert.equal((csv.match(/"NotFound"/g) || []).length, 2);
  assert.ok(csv.includes("No clean verdict"));
});
test("stop aborts in flight and downloads partial report, no hidden requests continue", async () => {
  const h = harness();
  await h.load("Hash\n" + A + "\n" + B);
  await h.probe();
  h.replies.push({ hang: true });
  await h.get("run").click();
  await h.pump(() => h.calls.length === 2);
  await h.get("stop").click();
  await h.pump(() => h.get("stop").disabled);
  const csv = await h.csv();
  assert.ok(csv.includes('"Aborted"')); assert.ok(csv.includes('"NotProcessed"'));
  assert.ok(h.document.downloads.length > 0);
  assert.equal(h.calls.length, 2);
});
test("destroy stops waits, removes panel, and does not change fetch or XHR handlers", async () => {
  const h = harness();
  const fetch = h.context.window.fetch;
  await h.load("Hash\n" + A + "\n" + B);
  await h.probe();
  await h.get("run").click();
  await h.get("destroy").click();
  await h.pump(() => !h.get("mde-local-hash-validator"));
  assert.equal(h.context.window.fetch, fetch);
  assert.equal(h.calls.length, 1);
  assert.ok(h.document.downloads.length > 0);
});
test("API Explorer bridge uses controller replies rather than fetch, with input duplicates", async () => {
  const h = harness();
  await h.load("Hash,Action\n" + A + ",Block\n" + B + ",Block\n" + A + ",Block\n" + "0".repeat(32) + ",Block");
  const bridge = h.get("mde-local-hash-validator").mdeLocalBridge;
  bridge.setExplorerMode();
  assert.equal(h.get("run").disabled, true);
  assert.equal(bridge.validateExplorer(JSON.stringify(file(A)), A), true);
  bridge.approveExplorer();
  await h.get("run").click();
  for (const hash of [A, B]) {
    await h.pump(() => !!bridge.state().pending);
    const pending = bridge.state().pending;
    assert.equal(pending.hash, hash);
    assert.equal(bridge.completeExplorer(pending.id + 99, {}), false);
    bridge.completeExplorer(pending.id, { http: 200, body: JSON.stringify({ ...file(hash), isValidCertificate: false }) });
  }
  await h.pump(() => bridge.state().finished);
  assert.equal(h.calls.length, 0);
  const csv = bridge.csv();
  assert.ok(csv.includes('"Block"'));
  assert.ok(csv.includes('"false"'));
  assert.ok(csv.includes('"true","1"'));
  assert.ok(csv.includes('"Unsupported"'));
});
test("API Explorer wrong identity and unauthorized replies stop with partial reports", async () => {
  for (const payload of [{ http: 200, body: JSON.stringify(file(B)) }, { http: 401 }]) {
    const h = harness();
    await h.load("Hash\n" + A + "\n" + B);
    const bridge = h.get("mde-local-hash-validator").mdeLocalBridge;
    bridge.setExplorerMode(); bridge.approveExplorer();
    await h.get("run").click();
    await h.pump(() => !!bridge.state().pending);
    bridge.completeExplorer(bridge.state().pending.id, payload);
    await h.pump(() => !bridge.state().busy);
    assert.equal(bridge.state().terminalError, true);
    assert.equal(bridge.state().pending, null);
    assert.ok(bridge.csv().includes('"NotProcessed"'));
    assert.ok(bridge.csv().includes(payload.http === 401 ? '"Unauthorized"' : '"ResponseMismatch"'));
    assert.ok(h.document.downloads.length > 0);
  }
});
test("API Explorer Stop clears the pending controller request and preserves partial results", async () => {
  const h = harness();
  await h.load("Hash\n" + A);
  const bridge = h.get("mde-local-hash-validator").mdeLocalBridge;
  bridge.setExplorerMode(); bridge.approveExplorer();
  await h.get("run").click();
  await h.pump(() => !!bridge.state().pending);
  await h.get("stop").click();
  await h.pump(() => !bridge.state().busy);
  assert.equal(bridge.state().pending, null);
  assert.equal(bridge.state().stopRequested, true);
  assert.ok(bridge.csv().includes('"Aborted"'));
});
test("API Explorer Run query selector requires exactly one visible enabled button", () => {
  const script = fs.readFileSync(path.join(__dirname, "ApiExplorer.Transport.ps1"), "utf8");
  const expression = script.match(/function Get-ExplorerRunExpression[\s\S]*?return @'\r?\n([\s\S]*?)\r?\n'@/)[1];
  const button = (text, disabled = false, visible = true) => ({
    textContent: text, disabled, count: 0, style: { display: "block", visibility: "visible" },
    getClientRects() { return visible ? [{}] : []; }, getAttribute() { return null; }, click() { this.count++; }
  });
  const a = button("Run query"), b = button("Run query");
  const evaluate = buttons => vm.runInNewContext(expression, {
    document: { querySelectorAll: () => buttons }, getComputedStyle: b => b.style
  });
  assert.equal(evaluate([a]), "clicked"); assert.equal(a.count, 1);
  assert.equal(evaluate([a, b]), "ambiguous"); assert.equal(a.count, 1);
  assert.equal(evaluate([button("Run query", true)]), "disabled");
  assert.equal(evaluate([button("Run query", false, false)]), "ambiguous");
  assert.equal(evaluate([button("Run")]), "ambiguous");
});
