"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const zlib = require("node:zlib");
const code = fs.readFileSync(path.join(__dirname, "Decode-OscarTranscript.js"), "utf8");
let checks = 0;
const context = vm.createContext({});
vm.runInContext(code, context, { timeout: 5000 });
function decode(body) {
    context.inputBody = body;
    return JSON.parse(JSON.stringify(vm.runInContext(
        "decodeOscarTranscript(inputBody)", context, { timeout: 5000 })));
}
function equal(actual, expected) { assert.deepEqual(actual, expected); checks++; }
function rejected(body, pattern) { assert.throws(() => decode(body), pattern); checks++; }
function wrapper(result) {
    return { exit_code: 0, script_errors: "", script_output:
        "**********************\r\nTranscript started\r\n" + JSON.stringify(result) +
        "\r\n**********************\r\nTranscript ended" };
}
function envelope(bytes) {
    return { "$content-type": "application/octet-stream", "$content": bytes.toString("base64") };
}
const result = { jobId: "a".repeat(32), collectionState: "Collected", exitCode: 0, artifacts: [] };
const text = JSON.stringify(wrapper(result));
equal(decode(wrapper(result)), result);
equal(decode(text), result);
equal(decode("\ufeff" + text), result);
equal(decode(envelope(Buffer.from(text))), result);
equal(decode(envelope(Buffer.from("\ufeff" + text))), result);
for (const options of [{ level: 0 }, { strategy: zlib.constants.Z_FIXED },
    { level: 9 }, { level: 1 }, { strategy: zlib.constants.Z_HUFFMAN_ONLY },
    { strategy: zlib.constants.Z_RLE }]) {
    equal(decode(envelope(zlib.gzipSync(text, options))), result);
}
const archiveReceipt = { jobId: "b".repeat(32), state: "ChunksStaged", chunks: [] };
for (let index = 0; index < 16; index++) {
    archiveReceipt.chunks.push({ index, offsetBytes: index * 134217728, lengthBytes: 134217728,
        sha256: "ABCDEF0123456789".repeat(4),
        localPath: "C:\\ProgramData\\OscarLR\\" + "b".repeat(32) + "\\transport128\\part001.chunk" +
            String(index).padStart(3, "0") + ".bin" });
}
equal(decode(envelope(zlib.gzipSync(JSON.stringify(wrapper(archiveReceipt))))), archiveReceipt);
const unicode = { name: "Synthetic \u00e9 \u20ac \ud83d\ude00", literal: "\u0000\r\n\t" };
equal(decode(envelope(zlib.gzipSync(JSON.stringify(wrapper(unicode))))), unicode);
const largeWrapper = { ...wrapper(result), script_output: "x".repeat(900000) + "\n" +
    JSON.stringify(result) + "\nend" };
equal(decode(envelope(Buffer.from(JSON.stringify(largeWrapper)))), result);
equal(decode(envelope(zlib.gzipSync(JSON.stringify(largeWrapper)))), result);
function checksum(bytes) {
    let crc = 0xffffffff;
    for (const byte of bytes) {
        crc ^= byte;
        for (let bit = 0; bit < 8; bit++) {
            crc = (crc >>> 1) ^ ((crc & 1) ? 0xedb88320 : 0);
        }
    }
    return (crc ^ 0xffffffff) >>> 0;
}
const basic = zlib.gzipSync(text);
const optHeader = Buffer.concat([basic.subarray(0, 10), Buffer.from([2,0,10,20]),
    Buffer.from("name\0comment\0")]);
optHeader[3] = 4 | 8 | 16 | 2;
const headerCrc = Buffer.alloc(2);
headerCrc.writeUInt16LE(checksum(optHeader) & 65535);
const optGzip = Buffer.concat([optHeader, headerCrc, basic.subarray(10)]);
equal(decode(envelope(optGzip)), result);
const wrongHeaderCrc = Buffer.from(optGzip);
wrongHeaderCrc[optHeader.length] ^= 1;
rejected(envelope(wrongHeaderCrc), /header checksum/);
for (const length of [0,1,2,8,10,17,basic.length - 1]) {
    rejected(envelope(basic.subarray(0, length)), /./);
}
const corruptCrc = Buffer.from(basic);
corruptCrc[corruptCrc.length - 8] ^= 1;
rejected(envelope(corruptCrc), /checksum/);
const corruptSize = Buffer.from(basic);
corruptSize[corruptSize.length - 1] ^= 1;
rejected(envelope(corruptSize), /length/);
const corruptHeader = Buffer.from(basic);
corruptHeader[3] = 224;
rejected(envelope(corruptHeader), /header/);
const reservedBlock = Buffer.from(basic);
reservedBlock[10] = 7;
rejected(envelope(reservedBlock), /reserved deflate/);
rejected(envelope(Buffer.concat([basic, basic])), /trailing|checksum/);
rejected(envelope(Buffer.concat([basic, Buffer.from([0])])), /trailing|checksum/);
rejected(envelope(zlib.gzipSync("x".repeat(1048577))), /size|back reference/);
rejected(envelope(Buffer.alloc(1048577)), /size|encoding/);
rejected({ $content: "AB==" }, /noncanonical/);
rejected({ $content: "AAB=" }, /noncanonical/);
rejected({ $content: "!!!=" }, /encoding/);
rejected({ $content: "AA=" }, /encoding/);
rejected({ $content: "AA==\n" }, /encoding/);
for (const bytes of [[0xc0,0x80],[0xed,0xa0,0x80],[0xf4,0x90,0x80,0x80],
    [0x80],[0xe2,0x82],[0xe0,0x80,0x80],[0xf0,0x80,0x80,0x80]]) {
    rejected(envelope(Buffer.from(bytes)), /UTF8/);
}
rejected({ ...wrapper(result), exit_code: 1 }, /wrapper|failure/);
rejected({ ...wrapper(result), exit_code: "0" }, /wrapper|failure/);
rejected({ ...wrapper(result), script_errors: "failed" }, /wrapper|failure/);
rejected({ ...wrapper(result), script_errors: {} }, /wrapper|failure/);
rejected({ ...wrapper(result), script_output: "{}\n{}" }, /one bounded/);
rejected({ ...wrapper(result), script_output: "nothing" }, /one bounded/);
rejected({ ...wrapper(result), script_output: "[" + "{}" + "]" }, /one bounded/);
rejected({ ...wrapper(result), script_output: '{"name":"' + "a".repeat(65536) + '"}' }, /one bounded/);
rejected(null, /wrapper/);
rejected([], /wrapper/);
rejected("a".repeat(1048577), /size/);

let seed = 123456789;
function random() {
    seed ^= seed << 13; seed ^= seed >>> 17; seed ^= seed << 5;
    return seed >>> 0;
}
const strategies = [zlib.constants.Z_DEFAULT_STRATEGY, zlib.constants.Z_FILTERED,
    zlib.constants.Z_HUFFMAN_ONLY, zlib.constants.Z_RLE, zlib.constants.Z_FIXED];
const start = Date.now();
for (let test = 0; test < 300; test++) {
    let value = "";
    const count = random() % 12000;
    for (let i = 0; i < count; i++) {
        value += String.fromCharCode(32 + random() % (test % 2 ? 95 : 3));
    }
    const fixture = { test, value, markers: [null, true, false, 1, "x"] };
    const compressed = zlib.gzipSync(JSON.stringify(wrapper(fixture)), {
        level: test % 10, strategy: strategies[test % strategies.length]
    });
    equal(decode(envelope(compressed)), fixture);
}
const fixedDateContext = vm.createContext({ inputBody: wrapper(result),
    Date: { now: (() => { let calls = 0; return () => calls++ ? 4001 : 0; })() } });
vm.runInContext(code, fixedDateContext);
assert.throws(() => vm.runInContext("decodeOscarTranscript(inputBody)", fixedDateContext), /deadline/);
checks++;
assert.ok(!/\brequire\s*\(|\bBuffer\b|\bprocess\b|\bfetch\s*\(/.test(code));
checks++;
console.log("Transcript checks passed: " + checks + ". Property fixtures: 300. Elapsed ms: " +
    (Date.now() - start) + ". No cloud or endpoint actions.");
