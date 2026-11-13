/* Paste this entire file into Edge DevTools on the authorized Defender portal.
   No endpoint is supplied by this tool. Node loads only the deterministic core. */
(function () {
  "use strict";
  const ORIGIN = "https://security.apps.mil";
  const ALLOWED_ORIGINS = [ORIGIN, "https://security.microsoft.com"];
  const MAX_BYTES = 1024 * 1024;
  const COLUMNS = [
    "InputRow", "IndicatorValue", "IndicatorType", "NormalizedHash", "ResolvedIndicatorType",
    "LookupStatus", "HttpStatus", "Sha1", "Sha256", "DeterminationType", "ThreatName",
    "MalwareSignature", "GlobalPrevalence", "GlobalFirstObserved", "GlobalLastObserved",
    "Size", "FileType", "IsPeFile", "FilePublisher", "FileProductName", "Signer", "Issuer",
    "SignerHash", "IsValidCertificate", "InputDuplicate", "DuplicateOfInputRow", "Error", "QueriedAtUtc",
    "PortalOrigin", "IdentityConfirmation"
  ];
  const FIELD_MAP = {
    Sha1: "sha1", Sha256: "sha256", DeterminationType: "determinationType",
    ThreatName: "determinationValue", MalwareSignature: "determinationValue",
    GlobalPrevalence: "globalPrevalence", GlobalFirstObserved: "globalFirstObserved",
    GlobalLastObserved: "globalLastObserved", Size: "size", FileType: "fileType",
    IsPeFile: "isPeFile", FilePublisher: "filePublisher", FileProductName: "fileProductName",
    Signer: "signer", Issuer: "issuer", SignerHash: "signerHash",
    IsValidCertificate: "isValidCertificate"
  };
  function fail(message, status = "ResponseMismatch", http = "") {
    const error = new Error(message);
    error.status = status;
    error.http = http;
    return error;
  }
  function classify(value, declared = "") {
    const hash = String(value).trim().toLowerCase();
    const label = String(declared).trim().toLowerCase().replace(/[\s_-]/g, "");
    const otherTypes = { url: "Url", domain: "DomainName", domainname: "DomainName",
      ip: "IpAddress", ipaddress: "IpAddress", ipv4: "IpAddress", ipv6: "IpAddress" };
    if (otherTypes[label] || (!label && (/^https?:\/\//i.test(hash) ||
        /^(?:[a-z0-9-]+\.)+[a-z]{2,}$/.test(hash) || /^\d{1,3}(?:\.\d{1,3}){3}$/.test(hash)))) {
      return { hash: "", type: otherTypes[label] || "NonFileIndicator", status: "NotEvaluated",
        error: "URL, domain, and IP indicators are not evaluated by a file hash lookup. No request sent." };
    }
    const type = /^[a-f0-9]{40}$/.test(hash) ? "FileSha1" :
      /^[a-f0-9]{64}$/.test(hash) ? "FileSha256" :
        /^[a-f0-9]{32}$/.test(hash) ? "FileMd5" : "Unknown";
    const aliases = { sha1: "FileSha1", filesha1: "FileSha1", sha256: "FileSha256",
      filesha256: "FileSha256", md5: "FileMd5", filemd5: "FileMd5" };
    if (type === "Unknown" || (label && aliases[label] !== type)) {
      return { hash, type, status: "InvalidInput", error: "Invalid hash or conflicting indicator type. No request sent." };
    }
    if (type === "FileMd5") {
      return { hash, type, status: "Unsupported", error: "MD5 is not supported. No request sent." };
    }
    return { hash, type, status: "", error: "" };
  }
  function parseCsv(text) {
    text = String(text).replace(/^\uFEFF/, "");
    const records = [];
    let record = [], cell = "", state = "start";
    const endCell = () => { record.push(cell); cell = ""; state = "start"; };
    const endRecord = () => { endCell(); records.push(record); record = []; };
    for (let i = 0; i < text.length; i++) {
      const ch = text[i];
      if (state === "quoted") {
        if (ch === '"') {
          if (text[i + 1] === '"') { cell += '"'; i++; } else state = "closed";
        } else cell += ch;
      } else if (ch === ",") endCell();
      else if (ch === "\r" || ch === "\n") {
        if (ch === "\r" && text[i + 1] === "\n") i++;
        endRecord();
      } else if (ch === '"' && state === "start") state = "quoted";
      else {
        if (state === "closed" || ch === '"') throw fail("Malformed CSV quoting.", "InvalidInput");
        cell += ch;
        state = "plain";
      }
    }
    if (state === "quoted") throw fail("Unclosed CSV quote.", "InvalidInput");
    if (cell !== "" || record.length || state !== "start") endRecord();
    if (!records.length) throw fail("CSV is empty.", "InvalidInput");
    const sourceHeaders = records.shift();
    const headers = sourceHeaders.map(x => x.trim().toLowerCase());
    if (headers.some(x => !x) || new Set(headers).size !== headers.length) {
      throw fail("Empty or duplicate CSV headers.", "InvalidInput");
    }
    const values = ["indicator value", "indicatorvalue", "value", "hash", "indicator", "sha256", "sha-256", "sha1", "sha-1", "md5"];
    const types = ["indicator type", "indicatortype", "type"];
    const indices = names => headers.flatMap((h, i) => names.includes(h) ? [i] : []);
    const vi = indices(values), ti = indices(types);
    if (vi.length !== 1 || ti.length > 1) {
      throw fail("Use exactly one Indicator Value column and at most one Indicator Type column. Aliases cannot be combined.", "InvalidInput");
    }
    if (!records.length || records.length > 10000) throw fail("CSV must contain 1 to 10000 data rows.", "InvalidInput");
    return records.map((r, i) => {
      if (r.length !== headers.length) throw fail("CSV column count mismatch at data row " + (i + 1) + ".", "InvalidInput");
      const value = r[vi[0]], declared = ti.length ? r[ti[0]] : "";
      return { row: i + 1, value, declared, sourceHeaders, sourceCells: r, ...classify(value, declared) };
    });
  }
  // Only complete path segments and complete query values can be hash slots.
  // Fixed parameters have a small conservative allowlist. Unknown parameters fail closed.
  function endpoint(raw, sample, origin = ORIGIN) {
    if (classify(sample).status) throw fail("Choose a valid SHA1 or SHA256 sample from the CSV.", "InvalidInput");
    if (!/^https:\/\//i.test(raw) || /[\s\\]/.test(raw)) throw fail("Use an absolute HTTPS request URL without whitespace.", "InvalidInput");
    let u;
    try { u = new URL(raw); } catch { throw fail("Invalid request URL.", "InvalidInput"); }
    if (!ALLOWED_ORIGINS.includes(origin) || u.origin !== origin || u.username || u.password || u.hash) throw fail("Only the exact selected portal origin without credentials or fragment is permitted.", "InvalidInput");
    if (/%(?:2f|5c|25)/i.test(u.pathname)) throw fail("Encoded path separators are not permitted.", "InvalidInput");
    const parts = u.pathname.split("/").map(x => {
      try { return decodeURIComponent(x); } catch { throw fail("Malformed URL encoding.", "InvalidInput"); }
    });
    if (parts.some(x => /(?:token|bearer|auth|login|signin|logout|secret|password|credential|delete|remove|submit|export|download)/i.test(x)) ||
        /\.(?:js|css|html?|json|png|svg|map|ico|woff2?)$/i.test(u.pathname)) {
      throw fail("Authentication, action, and static resource URLs are not permitted.", "InvalidInput");
    }
    // Apart from hashes, reject opaque or credential shaped path components.
    if (parts.some(x => x && x.toLowerCase() !== sample.toLowerCase() &&
        !/^[a-zA-Z][a-zA-Z0-9_-]{0,47}$/.test(x) && !/^\d{1,8}$/.test(x))) {
      throw fail("Opaque path components cannot be safely approved.", "InvalidInput");
    }
    const keys = new Set();
    let slots = parts.filter(x => x.toLowerCase() === sample.toLowerCase()).length;
    for (const [k, v] of u.searchParams) {
      if (keys.has(k.toLowerCase())) throw fail("Duplicate URL parameters are not permitted.", "InvalidInput");
      keys.add(k.toLowerCase());
      if (/token|auth|key|secret|sig|code|credential|password|session|cookie/i.test(k)) {
        throw fail("Credential shaped URL parameters are prohibited.", "InvalidInput");
      }
      if (v.toLowerCase() === sample.toLowerCase() && /^(?:id|hash|sha1|sha256|filehash)$/i.test(k)) slots++;
      else if (/^(?:api-version|version)$/i.test(k) && /^\d{1,4}(?:[.-]\d{1,2}){0,2}$/.test(v)) { /* fixed version */ }
      else if (/^(?:locale|culture)$/i.test(k) && /^[a-z]{2}(?:-[A-Z]{2})?$/.test(v)) { /* fixed locale */ }
      else if (/^tenantId$/i.test(k) && /^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(v)) { /* fixed tenant, manually checked */ }
      else throw fail("Unknown or unsafe URL parameter. Do not remove required parameters to force approval.", "InvalidInput");
    }
    if (!slots) throw fail("URL must contain the entire sample hash as a path segment or recognized query value.", "InvalidInput");
    return { url: u.href, sample: sample.toLowerCase(), length: sample.length, origin };
  }
  function lookupUrl(template, hash) {
    if (classify(hash).status || hash.length !== template.length) throw fail("This hash algorithm has not been probed.", "NotProbed");
    endpoint(template.url, template.sample, template.origin || ORIGIN);
    const u = new URL(template.url);
    u.pathname = u.pathname.split("/").map(p =>
      decodeURIComponent(p).toLowerCase() === template.sample ? hash : p).join("/");
    for (const [k, v] of [...u.searchParams]) if (v.toLowerCase() === template.sample) u.searchParams.set(k, hash);
    if (u.origin !== (template.origin || ORIGIN)) throw fail("Origin changed.");
    return u.href;
  }
  // A deliberately narrow adapter. This is recognition of an observed root file
  // object, not an assertion that any internal portal endpoint has this schema.
  function recognize(data, hash) {
    if (!data || typeof data !== "object" || Array.isArray(data)) throw fail("Expected a root file intelligence object.");
    const identity = hash.length === 40 ? "sha1" : "sha256";
    if (typeof data[identity] !== "string" || data[identity].toLowerCase() !== hash.toLowerCase()) {
      throw fail("Returned file identity does not match the requested hash.");
    }
    for (const [key, length] of [["sha1", 40], ["sha256", 64]]) {
      if (data[key] != null && (typeof data[key] !== "string" || !new RegExp("^[a-f0-9]{" + length + "}$", "i").test(data[key]))) {
        throw fail("Invalid returned hash field.");
      }
    }
    const strings = ["determinationType", "determinationValue", "globalFirstObserved", "globalLastObserved",
      "fileType", "filePublisher", "fileProductName", "signer", "issuer", "signerHash"];
    for (const key of strings) if (data[key] != null && (typeof data[key] !== "string" || data[key].length > 4096)) throw fail("Unexpected file field type or size.");
    for (const key of ["isPeFile", "isValidCertificate"]) if (data[key] != null && typeof data[key] !== "boolean") throw fail("Unexpected boolean field type.");
    for (const key of ["globalPrevalence", "size"]) if (data[key] != null && (typeof data[key] !== "number" || !Number.isFinite(data[key]) || data[key] < 0)) throw fail("Unexpected numeric field type.");
    const signals = ["globalPrevalence", "size", "isPeFile", "signer", "isValidCertificate", "globalFirstObserved", "fileType"];
    if (typeof data.determinationType !== "string" || !data.determinationType.trim() ||
        !signals.some(key => data[key] != null)) {
      throw fail("File intelligence schema not positively recognized. No generic JSON or wrapper adapter is enabled.");
    }
    const result = {};
    for (const [column, key] of Object.entries(FIELD_MAP)) result[column] = data[key] == null ? "" : data[key];
    return result;
  }
  function csvCell(value) {
    let s = value == null ? "" : String(value);
    if (/^[\s\u0000-\u001f]*[=+@-]/.test(s) || /^[\t\r\n]/.test(s)) s = "'" + s;
    return '"' + s.replace(/"/g, '""') + '"';
  }
  function reportCsv(rows, inputRows = []) {
    const originalHeaders = inputRows[0]?.sourceHeaders || [];
    const used = new Set(originalHeaders.map(h => h.trim().toLowerCase()));
    const added = COLUMNS.map(column => {
      let name = column;
      while (used.has(name.toLowerCase())) name = "MDE_" + name;
      used.add(name.toLowerCase());
      return name;
    });
    return "\uFEFF" + [[...originalHeaders, ...added], ...rows.map((r, i) =>
      [...(inputRows[i]?.sourceCells || []), ...COLUMNS.map(c => r[c] ?? "")])]
      .map(row => row.map(csvCell).join(",")).join("\r\n") + "\r\n";
  }
  function retryDelay(value, attempt, now = Date.now()) {
    let delay = Math.min(30000, 2500 * 2 ** attempt);
    if (value != null && value !== "") {
      const raw = String(value).trim();
      const n = /^\d+(?:\.\d+)?$/.test(raw) ? Number(raw) * 1000 : Date.parse(raw) - now;
      if (!Number.isFinite(n)) throw fail("Unusable Retry After header.", "RateLimited");
      if (n > 120000) throw fail("Retry After exceeds the safe two minute wait. Stop and retry later.", "RateLimited");
      delay = Math.max(delay, n, 0);
    }
    return delay;
  }
  const core = { ORIGIN, ALLOWED_ORIGINS, MAX_BYTES, COLUMNS, classify, parseCsv, endpoint, lookupUrl, recognize, csvCell, reportCsv, retryDelay };
  if (typeof module === "object" && module.exports) { module.exports = core; return; }
  if (!ALLOWED_ORIGINS.includes(location.origin) || window !== window.top) {
    throw new Error("Run only in a top level allowed Defender portal. No requests were made.");
  }
  const activeOrigin = location.origin;
  const PANEL_ID = "mde-local-hash-validator";
  if (document.getElementById(PANEL_ID)) throw new Error("A validator panel is already open. Use Destroy panel first.");
  const host = document.createElement("section");
  host.id = PANEL_ID;
  host.style.cssText = "position:fixed;right:16px;top:16px;width:460px;max-height:92vh;overflow:auto;z-index:2147483647;background:white;color:#182338;border:3px solid #245ca6;padding:16px;font:14px/1.5 system-ui;box-shadow:0 6px 24px #444";
  const root = host.attachShadow({ mode: "open" });
  const controls = [];
  function element(tag, text, parent = root) {
    const e = document.createElement(tag);
    if (text) e.textContent = text;
    parent.appendChild(e);
    return e;
  }
  function input(label, id, type = "text") {
    const l = element("label", label + " ");
    const e = element("input", "", l);
    e.id = id; e.type = type; controls.push(e);
    if (type === "text") { e.style.width = "95%"; e.autocomplete = "off"; e.spellcheck = false; }
    element("br");
    return e;
  }
  function button(label, id) {
    const b = element("button", label); b.id = id; b.type = "button"; b.style.margin = "4px";
    return b;
  }
  element("h2", "Local hash CSV validator");
  element("p", "Selected portal: " + activeOrigin + ". Identity is manual only. No endpoint or API authorization is assumed.");
  const identity = input("I verified the current Defender tenant and account", "identity-confirm", "checkbox");
  const picker = input("Select local CSV", "csv-file", "file"); picker.accept = ".csv,text/csv";
  const sample = input("Sample SHA1 or SHA256 from the CSV", "sample-hash");
  const urlInput = input("Observed same origin file information GET URL only", "observed-url");
  const observed = input("I observed this exact read only GET for this sample in an authorized portal file information action, without custom Authorization or CSRF requirements", "observed-confirm", "checkbox");
  const probe = button("Probe observed GET", "probe");
  const run = button("Run CSV lookups", "run");
  const stop = button("Stop", "stop");
  const download = button("Download report", "download");
  const destroy = button("Destroy panel", "destroy");
  const status = element("p", "Select a CSV, confirm identity, then probe an observed URL. No network capture is installed.");
  status.id = "status"; status.setAttribute("role", "status"); status.setAttribute("aria-live", "polite");
  element("p", "Found is not malicious. NotFound is not clean. Missing fields remain empty. Downloaded reports may be sensitive.");
  document.documentElement.appendChild(host);
  let rows = [], report = [], templates = new Map(), controller = null, busy = false, dead = false;
  let destroying = false, loading = false, generation = 0, lastStart = -Infinity, revision = 0, finished = false;
  let explorerMode = false, explorerApproved = false, explorerPending = null, explorerSequence = 0;
  let stopRequested = false, terminalError = false;
  const say = message => { status.textContent = message; };
  const checkHost = () => {
    if (location.origin !== activeOrigin || window !== window.top || !identity.checked || !host.isConnected || dead) {
      throw fail("Portal host or manual identity confirmation is no longer valid.", "Stopped");
    }
  };
  function refresh() {
    controls.forEach(c => { c.disabled = busy || loading; });
    probe.disabled = busy || loading || !rows.length || dead;
    if (explorerMode) {
      probe.disabled = true; sample.disabled = true; urlInput.disabled = true; observed.disabled = true;
    }
    run.disabled = busy || loading || !rows.length || !(explorerMode ? explorerApproved : templates.size) || dead;
    stop.disabled = !busy;
    download.disabled = !report.length;
  }
  function save() {
    if (!report.length) return;
    const blob = new Blob([reportCsv(report, rows)], { type: "text/csv;charset=utf-8" });
    const href = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = href; a.download = "MDE-hash-report-" + new Date().toISOString().replace(/[:.]/g, "") + ".csv";
    root.appendChild(a); a.click(); a.remove();
    setTimeout(() => URL.revokeObjectURL(href), 1000);
  }
  function abortError() { return fail("Stopped by user or panel removal.", "Aborted"); }
  function sleep(ms, signal) {
    return new Promise((resolve, reject) => {
      if (signal.aborted) { reject(abortError()); return; }
      const abort = () => { clearTimeout(timer); signal.removeEventListener("abort", abort); reject(abortError()); };
      const timer = setTimeout(() => { signal.removeEventListener("abort", abort); resolve(); }, ms);
      signal.addEventListener("abort", abort, { once: true });
    });
  }
  async function boundedJson(response, signal) {
    if (!/\bapplication\/(?:[\w.-]+\+)?json\b/i.test(response.headers.get("content-type") || "")) {
      throw fail("Non JSON response or possible sign in page. Stopped.", "ResponseMismatch", response.status);
    }
    if (Number(response.headers.get("content-length")) > MAX_BYTES || !response.body) {
      throw fail("Response missing or exceeds the one MiB bound.");
    }
    const reader = response.body.getReader(), chunks = [];
    let size = 0;
    try {
      while (true) {
        if (signal.aborted) throw abortError();
        const { done, value } = await reader.read();
        if (done) break;
        size += value.byteLength;
        if (size > MAX_BYTES) throw fail("Response exceeds the one MiB bound.");
        chunks.push(value);
      }
    } finally { await reader.cancel().catch(() => {}); reader.releaseLock(); }
    const bytes = new Uint8Array(size);
    let pos = 0;
    for (const chunk of chunks) { bytes.set(chunk, pos); pos += chunk.byteLength; }
    try { return JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(bytes)); }
    catch { throw fail("Invalid JSON response. Stopped."); }
  }
  async function lookup(template, hash, signal, isProbe) {
    if (explorerMode) {
      if (!explorerApproved) throw fail("API Explorer replay probe is required.", "NotProbed");
      return new Promise((resolve, reject) => {
        const id = ++explorerSequence;
        const abort = () => {
          clearTimeout(timer);
          signal.removeEventListener("abort", abort);
          if (explorerPending?.id === id) explorerPending = null;
          stopRequested = true;
          reject(abortError());
        };
        const timer = setTimeout(() => {
          signal.removeEventListener("abort", abort);
          explorerPending = null;
          reject(fail("API Explorer controller did not finish within ten minutes.", "RequestFailed"));
        }, 600000);
        explorerPending = { id, hash, finish(payload) {
          clearTimeout(timer); signal.removeEventListener("abort", abort); explorerPending = null;
          try {
            if (payload.errorStatus) throw fail(payload.error || "API Explorer stopped.", payload.errorStatus, payload.http || "");
            if (payload.http === 200) resolve({ ...recognize(JSON.parse(payload.body), hash),
              LookupStatus: "Found", HttpStatus: 200, Error: "" });
            else if (payload.http === 404) resolve({ LookupStatus: "NotFound", HttpStatus: 404,
              Error: "HTTP 404 from the observed file lookup. This is not a clean verdict." });
            else throw fail("API Explorer returned HTTP " + payload.http + ". Stopped.",
              payload.http === 401 ? "Unauthorized" : payload.http === 403 ? "Forbidden" :
                payload.http === 429 ? "RateLimited" : "RequestFailed", payload.http || "");
          } catch (error) {
            reject(error.status ? error : fail("API Explorer returned invalid file JSON."));
          }
        } };
        signal.addEventListener("abort", abort, { once: true });
        if (signal.aborted) abort();
      });
    }
    const url = lookupUrl(template, hash);
    for (let attempt = 0; attempt <= 3; attempt++) {
      checkHost();
      await sleep(Math.max(0, 2500 - (performance.now() - lastStart)), signal);
      checkHost();
      if (signal.aborted) throw abortError();
      lastStart = performance.now();
      const request = new AbortController();
      let timeout = false;
      const forward = () => request.abort();
      signal.addEventListener("abort", forward, { once: true });
      const timer = setTimeout(() => { timeout = true; request.abort(); }, 30000);
      let response, transportFailure = false;
      try {
        // No captured headers, bearer tokens, API host substitution, or redirects.
        response = await window.fetch(url, { method: "GET", credentials: "same-origin", mode: "same-origin",
          redirect: "error", cache: "no-store", referrerPolicy: "no-referrer", signal: request.signal });
        if (response.redirected || response.url !== url || new URL(response.url).origin !== activeOrigin) {
          throw fail("Redirect or response URL mismatch. No endpoint adopted.");
        }
        const http = response.status;
        if (http === 401 || http === 403) throw fail("Authorization rejected. No credential fallback is attempted.", http === 401 ? "Unauthorized" : "Forbidden", http);
        if (/html/i.test(response.headers.get("content-type") || "")) throw fail("HTML or possible sign in response. Stopped.", "ResponseMismatch", http);
        if (http === 404 && !isProbe) return { LookupStatus: "NotFound", HttpStatus: http, Error: "HTTP 404 from the probed lookup. No clean verdict is implied." };
        if (http === 200) {
          const fields = recognize(await boundedJson(response, request.signal), hash);
          return { ...fields, LookupStatus: "Found", HttpStatus: http, Error: "" };
        }
        if (http === 429 || (http >= 500 && http <= 599)) {
          if (attempt === 3) throw fail("HTTP retry limit reached.", http === 429 ? "RateLimited" : "RequestFailed", http);
          const wait = retryDelay(response.headers.get("retry-after"), attempt);
          say("HTTP " + http + ". Waiting " + Math.ceil(wait / 1000) + " seconds before retry.");
          // Response body is never collected for retryable failures.
          if (response.body) await response.body.cancel().catch(() => {});
          clearTimeout(timer); signal.removeEventListener("abort", forward);
          await sleep(wait, signal);
          continue;
        }
        throw fail(isProbe ? "Probe did not return HTTP 200 file intelligence." : "Unexpected HTTP response. Stopped.", "RequestFailed", http);
      } catch (error) {
        if (signal.aborted) throw abortError();
        if (error.status) throw error;
        // Fetch TypeError may be a denied redirect, CORS, or unavailable network.
        // None can establish authorization. Retrying never changes credentials.
        if (error instanceof TypeError || timeout) transportFailure = true;
        else throw fail("Unexpected response processing failure.");
      } finally {
        clearTimeout(timer); signal.removeEventListener("abort", forward);
        if (response && response.body && !response.body.locked) await response.body.cancel().catch(() => {});
      }
      if (transportFailure) {
        if (attempt === 3) throw fail("Transport, redirect, policy, or timeout failure after bounded retries. No credential fallback.", "RequestFailed");
        await sleep(retryDelay(null, attempt), signal);
      }
    }
    throw fail("No result.", "RequestFailed");
  }
  function initialReport() {
    const seen = new Map();
    return rows.map(row => {
      const isHash = /^[a-f0-9]{32}$|^[a-f0-9]{40}$|^[a-f0-9]{64}$/.test(row.hash);
      const previous = isHash ? seen.get(row.hash) : undefined;
      if (isHash && previous == null) seen.set(row.hash, row.row);
      return {
      InputRow: row.row, IndicatorValue: row.value, IndicatorType: row.declared,
      NormalizedHash: row.hash, ResolvedIndicatorType: row.type, LookupStatus: row.status || "NotProcessed",
      InputDuplicate: previous != null, DuplicateOfInputRow: previous ?? "",
      Error: row.error, PortalOrigin: activeOrigin, IdentityConfirmation: "Manual only, not automatically verified"
      };
    });
  }
  function remove() {
    dead = true; generation++;
    observer.disconnect(); window.removeEventListener("pagehide", onPageHide);
    host.remove(); rows = []; report = []; templates.clear(); urlInput.value = ""; sample.value = "";
    delete host.mdeLocalBridge;
  }
  async function operation(work) {
    if (busy || loading || dead) return;
    busy = true; controller = new AbortController(); finished = false; stopRequested = false; terminalError = false; refresh();
    let failed = false;
    try { checkHost(); await work(controller.signal); }
    catch (error) {
      failed = true; templates.clear(); explorerApproved = false; terminalError = true; revision++;
      say(error.status ? error.message + " Partial report is available." : "Unexpected local failure. Partial report is available.");
    } finally {
      busy = false; controller = null;
      if (failed || destroying) save();
      if (destroying) remove(); else refresh();
    }
  }
  function loadText(text) {
    rows = parseCsv(text); report = initialReport(); revision++; finished = false;
    sample.value = rows.find(r => !r.status)?.hash || "";
    say("Loaded " + rows.length + " rows locally. Confirm identity and probe each required hash algorithm.");
  }
  picker.addEventListener("change", async () => {
    if (busy || loading || dead) return;
    const file = picker.files[0], current = ++generation;
    rows = []; report = []; templates.clear();
    loading = true; refresh();
    try {
      if (!file || file.size > 5 * MAX_BYTES) throw fail("Select a CSV no larger than five MiB.", "InvalidInput");
      const text = await file.text();
      if (dead || current !== generation) return;
      loadText(text);
    } catch (error) { say(error.status ? error.message : "Local CSV could not be read."); }
    finally { loading = false; refresh(); }
  });
  identity.addEventListener("change", () => { templates.clear(); explorerApproved = false; refresh(); });
  probe.addEventListener("click", () => operation(async signal => {
    if (!observed.checked) throw fail("Confirm the observed read only GET first.", "InvalidInput");
    const hash = sample.value.trim().toLowerCase();
    if (!rows.some(r => !r.status && r.hash === hash)) throw fail("Sample must be a supported hash in the selected CSV.", "InvalidInput");
    const template = endpoint(urlInput.value.trim(), hash, activeOrigin);
    templates.delete(hash.length);
    say("Probing the observed GET with only the existing same origin session. No headers are copied.");
    await lookup(template, hash, signal, true);
    templates.set(hash.length, template);
    urlInput.value = "";
    observed.checked = false;
    say("Probe succeeded for " + (hash.length === 40 ? "SHA1" : "SHA256") + ". Ready algorithms: " +
      [...templates.keys()].map(n => n === 40 ? "SHA1" : "SHA256").join(", ") +
      ". Other algorithms require a separate observed URL and probe.");
  }));
  run.addEventListener("click", () => operation(async signal => {
    if (!(explorerMode ? explorerApproved : templates.size)) throw fail("A successful replay probe is required.", "NotProbed");
    report = initialReport(); revision++;
    const cache = new Map();
    for (let i = 0; i < rows.length; i++) {
      const row = rows[i], record = report[i];
      if (signal.aborted) throw abortError();
      checkHost();
      if (row.status) continue;
      const template = explorerMode && explorerApproved ? { explorer: true } : templates.get(row.hash.length);
      if (!template) {
        record.LookupStatus = "NotProbed"; record.Error = "No successful probe for this hash algorithm. No request sent."; revision++; continue;
      }
      if (cache.has(row.hash)) {
        const previous = cache.get(row.hash);
        Object.assign(record, previous.result, { DuplicateOfInputRow: previous.row });
        revision++;
        continue;
      }
      say("Looking up data row " + (i + 1) + " of " + rows.length + ". Stop cancels requests and waits.");
      try {
        const result = await lookup(template, row.hash, signal, false);
        result.QueriedAtUtc = new Date().toISOString();
        Object.assign(record, result);
        revision++;
        cache.set(row.hash, { row: row.row, result });
      } catch (error) {
        record.LookupStatus = error.status || "RequestFailed";
        record.HttpStatus = error.http || ""; record.Error = error.status ? error.message : "Request failed.";
        record.QueriedAtUtc = new Date().toISOString();
        revision++;
        throw error;
      }
    }
    finished = true; revision++;
    say("CSV processing complete. Report includes all original columns and rows in order. No deletion recommendation is made.");
  }));
  stop.addEventListener("click", () => { stopRequested = true; if (controller) controller.abort(); });
  download.addEventListener("click", save);
  destroy.addEventListener("click", () => {
    destroying = true;
    if (controller) controller.abort(); else { save(); remove(); }
  });
  function onPageHide() {
    destroying = true;
    if (controller) controller.abort(); else remove();
  }
  window.addEventListener("pagehide", onPageHide);
  const observer = new MutationObserver(() => {
    if (!host.isConnected) { destroying = true; if (controller) controller.abort(); else remove(); }
  });
  observer.observe(document.documentElement, { childList: true });
  // Narrow local CDP bridge for the companion launcher. No portal network
  // events, stored credentials, request headers, or authentication data are exposed.
  host.mdeLocalBridge = Object.freeze({
    loadCsv(text) {
      if (busy || loading || dead) throw fail("Panel is busy.");
      if (new TextEncoder().encode(text).byteLength > 5 * MAX_BYTES) throw fail("CSV exceeds five MiB.", "InvalidInput");
      templates.clear(); loadText(text); refresh(); return rows.length;
    },
    state() { return { busy, revision, finished, rows: rows.length, status: status.textContent,
      identityConfirmed: identity.checked && location.origin === activeOrigin && host.isConnected && !dead,
      stopRequested, terminalError, pending: explorerPending ? { id: explorerPending.id, hash: explorerPending.hash } : null }; },
    csv() { return reportCsv(report, rows); },
    stop() { stopRequested = true; if (controller) controller.abort(); return true; },
    hasSupportedHash(hash) { return rows.some(r => !r.status && r.hash === hash); },
    firstSupportedHash() {
      const row = rows.find(r => !r.status && (r.type === "FileSha1" || r.type === "FileSha256"));
      return row ? { hash: row.hash, type: row.type, row: row.row } : null;
    },
    confirmIdentityFromController() {
      if (location.origin !== activeOrigin || window !== window.top || !host.isConnected || dead || busy) {
        throw fail("Controller identity reflection requires the current live portal panel.", "Stopped");
      }
      identity.checked = true;
      templates.clear(); explorerApproved = false;
      refresh(); return true;
    },
    recordStopReason(stage, category) {
      if (!/^Explorer(?:Setup|Capture|Validate|Replay|Approve)$/.test(stage) ||
          !/^[A-Za-z]{1,64}$/.test(category)) throw fail("Invalid sanitized stop classification.");
      let count = 0;
      for (const record of report) {
        if (record.LookupStatus === "NotProcessed" && !record.Error) {
          record.Error = "Stopped before lookup. Stage=" + stage + "; Category=" + category +
            ". No CSV lookup result was obtained.";
          count++;
        }
      }
      if (count) revision++;
      return count;
    },
    setExplorerMode() {
      if (busy) throw fail("Panel is busy.");
      explorerMode = true; explorerApproved = false; templates.clear(); stopRequested = false;
      say("API Explorer mode. Confirm identity, then follow the launcher single sample capture and replay prompts.");
      refresh(); return true;
    },
    validateExplorer(body, hash) {
      checkHost();
      if (new TextEncoder().encode(body).byteLength > MAX_BYTES) throw fail("File response exceeds one MiB.");
      recognize(JSON.parse(body), hash); return true;
    },
    approveExplorer() {
      checkHost();
      if (!explorerMode || busy) throw fail("API Explorer mode is not ready.");
      explorerApproved = true;
      say("API Explorer sample capture and replay verified. Click Run CSV lookups. Keep the original API Explorer query unchanged.");
      refresh(); return true;
    },
    completeExplorer(id, payload) {
      if (!explorerPending || explorerPending.id !== id) return false;
      explorerPending.finish(payload); return true;
    }
  });
  refresh();
})();
