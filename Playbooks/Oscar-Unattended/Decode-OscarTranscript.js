// Metadata only. Archive transport must never enter this decoder.
function decodeOscarTranscript(body) {
    "use strict";
    var limit = 1048576;
    var deadline = Date.now() + 3000;
    function fail(message) { throw new Error("Oscar transcript: " + message); }
    function budget() {
        if (Date.now() > deadline) { fail("decoder deadline exceeded"); }
    }
    function base64(value) {
        if (typeof value !== "string" || value.length > 1398104 ||
            value.length % 4 !== 0 ||
            !/^[A-Za-z0-9+/]*={0,2}$/.test(value)) {
            fail("binary encoding rejected");
        }
        var alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
        var result = [];
        for (var i = 0; i < value.length; i += 4) {
            if ((i & 4095) === 0) { budget(); }
            var a = alphabet.indexOf(value[i]);
            var b = alphabet.indexOf(value[i + 1]);
            var c = value[i + 2] === "=" ? 0 : alphabet.indexOf(value[i + 2]);
            var d = value[i + 3] === "=" ? 0 : alphabet.indexOf(value[i + 3]);
            if ((value[i + 2] === "=" && (b & 15) !== 0) ||
                (value[i + 3] === "=" && value[i + 2] !== "=" && (c & 3) !== 0)) {
                fail("noncanonical binary encoding");
            }
            result.push((a << 2) | (b >>> 4));
            if (value[i + 2] !== "=") { result.push(((b & 15) << 4) | (c >>> 2)); }
            if (value[i + 3] !== "=") { result.push(((c & 3) << 6) | d); }
        }
        if (result.length > limit) { fail("transport size exceeded"); }
        return result;
    }
    function crc32(bytes, end) {
        var table = [];
        for (var i = 0; i < 256; i++) {
            var item = i;
            for (var j = 0; j < 8; j++) {
                item = (item >>> 1) ^ ((item & 1) ? 0xedb88320 : 0);
            }
            table.push(item >>> 0);
        }
        var crc = 0xffffffff;
        for (var n = 0; n < end; n++) {
            if ((n & 4095) === 0) { budget(); }
            crc = (crc >>> 8) ^ table[(crc ^ bytes[n]) & 255];
        }
        return (crc ^ 0xffffffff) >>> 0;
    }
    function gunzip(bytes) {
        if (bytes.length < 18 || bytes[0] !== 31 || bytes[1] !== 139 || bytes[2] !== 8 ||
            (bytes[3] & 224) !== 0) { fail("gzip header rejected"); }
        var flags = bytes[3];
        var pos = 10;
        var trailer = bytes.length - 8;
        function need(count) {
            if (pos + count > trailer) { fail("gzip header truncated"); }
        }
        if (flags & 4) {
            need(2);
            var extra = bytes[pos] | (bytes[pos + 1] << 8);
            pos += 2;
            need(extra);
            pos += extra;
        }
        for (var flag = 8; flag <= 16; flag *= 2) {
            if (flags & flag) {
                do { need(1); } while (bytes[pos++] !== 0);
            }
        }
        if (flags & 2) {
            need(2);
            if ((crc32(bytes, pos) & 65535) !== (bytes[pos] | (bytes[pos + 1] << 8))) {
                fail("gzip header checksum differs");
            }
            pos += 2;
        }
        var bit = pos * 8;
        function bits(count) {
            if (bit + count > trailer * 8) { fail("deflate truncated"); }
            var value = 0;
            for (var i = 0; i < count; i++, bit++) {
                value |= ((bytes[bit >>> 3] >>> (bit & 7)) & 1) << i;
            }
            return value;
        }
        function tree(lengths, maximum, allowSingle) {
            var counts = [];
            var codes = [];
            var map = Object.create(null);
            for (var i = 0; i <= maximum; i++) { counts[i] = 0; }
            var symbols = 0;
            for (var s = 0; s < lengths.length; s++) {
                var len = lengths[s];
                if (len < 0 || len > maximum) { fail("code length rejected"); }
                if (len) { counts[len]++; symbols++; }
            }
            var left = 1;
            for (var n = 1; n <= maximum; n++) {
                left = (left << 1) - counts[n];
                if (left < 0) { fail("oversubscribed Huffman tree"); }
            }
            if (symbols === 0 || (left !== 0 && !(allowSingle && symbols === 1 && counts[1] === 1))) {
                fail("incomplete Huffman tree");
            }
            var code = 0;
            for (var k = 1; k <= maximum; k++) {
                code = (code + counts[k - 1]) << 1;
                codes[k] = code;
            }
            for (var sym = 0; sym < lengths.length; sym++) {
                var size = lengths[sym];
                if (size) { map[(1 << size) + codes[size]++] = sym; }
            }
            return { map: map, max: maximum };
        }
        function symbol(t) {
            var value = 0;
            for (var length = 1; length <= t.max; length++) {
                value = (value << 1) | bits(1);
                var found = t.map[(1 << length) + value];
                if (found !== undefined) { return found; }
            }
            fail("invalid Huffman symbol");
        }
        var lengthBase = [3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258];
        var lengthExtra = [0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0];
        var distanceBase = [1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577];
        var distanceExtra = [0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13];
        var out = [];
        var finalBlock;
        do {
            budget();
            finalBlock = bits(1);
            var type = bits(2);
            if (type === 0) {
                bit = (bit + 7) & ~7;
                var stored = bits(16);
                if ((stored ^ 65535) !== bits(16)) { fail("stored block length differs"); }
                if (out.length + stored > limit) { fail("decoded size exceeded"); }
                for (var st = 0; st < stored; st++) { out.push(bits(8)); }
                continue;
            }
            if (type === 3) { fail("reserved deflate block"); }
            var literals = [];
            var distances = [];
            var literalTree;
            var distanceTree;
            if (type === 1) {
                for (var f = 0; f < 288; f++) {
                    literals.push(f < 144 ? 8 : f < 256 ? 9 : f < 280 ? 7 : 8);
                }
                for (var fd = 0; fd < 32; fd++) { distances.push(5); }
                literalTree = tree(literals, 15, true);
                distanceTree = tree(distances, 15, true);
            } else {
                var nl = bits(5) + 257;
                var nd = bits(5) + 1;
                var nc = bits(4) + 4;
                if (nl > 286 || nd > 30) { fail("dynamic alphabet rejected"); }
                var order = [16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15];
                var codeLengths = [];
                for (var cl = 0; cl < 19; cl++) { codeLengths[cl] = 0; }
                for (var ci = 0; ci < nc; ci++) { codeLengths[order[ci]] = bits(3); }
                var codeTree = tree(codeLengths, 7, false);
                var all = [];
                while (all.length < nl + nd) {
                    var cs = symbol(codeTree);
                    if (cs < 16) { all.push(cs); }
                    else {
                        if (cs === 16 && all.length === 0) { fail("repeat lacks predecessor"); }
                        var repeat = cs === 16 ? bits(2) + 3 : cs === 17 ? bits(3) + 3 : bits(7) + 11;
                        var repeated = cs === 16 ? all[all.length - 1] : 0;
                        if (all.length + repeat > nl + nd) { fail("code repeat overflow"); }
                        while (repeat--) { all.push(repeated); }
                    }
                }
                literals = all.slice(0, nl);
                distances = all.slice(nl);
                if (!literals[256]) { fail("missing end marker"); }
                literalTree = tree(literals, 15, true);
                // An absent distance alphabet is valid only for literal only data.
                distanceTree = distances.some(function (v) { return v !== 0; }) ? tree(distances, 15, true) : null;
            }
            for (;;) {
                if ((out.length & 4095) === 0) { budget(); }
                var ls = symbol(literalTree);
                if (ls === 256) { break; }
                if (ls < 256) {
                    if (out.length >= limit) { fail("decoded size exceeded"); }
                    out.push(ls);
                } else {
                    if (ls > 285 || distanceTree === null) { fail("length symbol rejected"); }
                    var run = lengthBase[ls - 257] + bits(lengthExtra[ls - 257]);
                    var ds = symbol(distanceTree);
                    if (ds > 29) { fail("distance symbol rejected"); }
                    var distance = distanceBase[ds] + bits(distanceExtra[ds]);
                    if (distance > out.length || out.length + run > limit) { fail("back reference rejected"); }
                    while (run--) { out.push(out[out.length - distance]); }
                }
            }
        } while (!finalBlock);
        if (Math.ceil(bit / 8) !== trailer) { fail("trailing or concatenated gzip data"); }
        function word(offset) {
            return (bytes[offset] | (bytes[offset + 1] << 8) |
                (bytes[offset + 2] << 16) | (bytes[offset + 3] << 24)) >>> 0;
        }
        if (word(trailer + 4) !== out.length || word(trailer) !== crc32(out, out.length)) {
            fail("gzip checksum or length differs");
        }
        return out;
    }
    function utf8(bytes) {
        var parts = [];
        for (var i = 0; i < bytes.length;) {
            if ((i & 4095) === 0) { budget(); }
            var first = bytes[i++];
            var needed = first < 128 ? 0 : first >= 194 && first <= 223 ? 1 :
                first >= 224 && first <= 239 ? 2 : first >= 240 && first <= 244 ? 3 : -1;
            if (needed < 0 || i + needed > bytes.length) { fail("invalid UTF8"); }
            var cp = first & (needed === 0 ? 127 : needed === 1 ? 31 : needed === 2 ? 15 : 7);
            for (var c = 0; c < needed; c++) {
                var next = bytes[i++];
                if ((next & 192) !== 128) { fail("invalid UTF8"); }
                cp = (cp << 6) | (next & 63);
            }
            if ((needed === 1 && cp < 128) || (needed === 2 && cp < 2048) ||
                (needed === 3 && cp < 65536) || cp > 1114111 ||
                (cp >= 55296 && cp <= 57343)) { fail("invalid UTF8"); }
            if (cp <= 65535) { parts.push(String.fromCharCode(cp)); }
            else {
                cp -= 65536;
                parts.push(String.fromCharCode(55296 + (cp >>> 10), 56320 + (cp & 1023)));
            }
        }
        return parts.join("");
    }
    var wrapper;
    if (body && typeof body === "object" && !Array.isArray(body) &&
        typeof body.$content === "string") {
        var binary = base64(body.$content);
        var decoded = binary[0] === 31 && binary[1] === 139 ? gunzip(binary) : binary;
        wrapper = JSON.parse(utf8(decoded).replace(/^\uFEFF/, ""));
    } else if (typeof body === "string") {
        if (body.length > limit) { fail("text size exceeded"); }
        wrapper = JSON.parse(body.replace(/^\uFEFF/, ""));
    } else { wrapper = body; }
    if (!wrapper || typeof wrapper !== "object" || Array.isArray(wrapper) ||
        wrapper.exit_code !== 0 || typeof wrapper.script_errors !== "string" ||
        wrapper.script_errors.trim() !== "" || typeof wrapper.script_output !== "string" ||
        wrapper.script_output.length > limit) { fail("script failure or wrapper rejected"); }
    var candidates = wrapper.script_output.split(/\r\n|\n|\r/).filter(function (line) {
        var trimmed = line.trim();
        return trimmed[0] === "{" && trimmed[trimmed.length - 1] === "}";
    });
    if (candidates.length !== 1 || candidates[0].length > 65536) { fail("expected one bounded JSON object"); }
    var result = JSON.parse(candidates[0]);
    if (!result || typeof result !== "object" || Array.isArray(result)) { fail("result object rejected"); }
    budget();
    return result;
}
