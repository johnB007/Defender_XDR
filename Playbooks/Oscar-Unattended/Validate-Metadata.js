/* Metadata contracts only. No transport decoder and no archive byte processing. */
function validateOscarStatus(value, job, device) {
    if (!value || value.jobId !== job || String(value.device).toLowerCase() !== device.toLowerCase() ||
        value.mode !== "Real") throw Error("StatusIdentityRejected");
    if (["Failed", "Partial", "TimedOut", "Cancelled"].indexOf(value.collectionState) >= 0 ||
        value.failureCode) throw Error("CollectionFailed");
    if (value.collectionState !== "Collected") {
        if (["Requested", "Running"].indexOf(value.collectionState) < 0) throw Error("UnknownCollectionState");
        return value;
    }
    if (value.rootProcessExitCode !== 0 || value.lrRetrievalEligible !== true ||
        !Array.isArray(value.partialFiles) || value.partialFiles.length !== 0 ||
        !Array.isArray(value.artifacts) || value.artifacts.length < 1 || value.artifacts.length > 32)
        throw Error("ManifestRejected");
    var stem = null;
    var names = {};
    value.artifacts.forEach(function (part, position) {
        var match = /^(.+)_([A-Fa-f0-9]{40})\.7z\.([0-9]{3})$/.exec(part.name);
        if (!match || Number(match[3]) !== position + 1 || names[part.name] ||
            !Number.isSafeInteger(part.lengthBytes) || part.lengthBytes < 1 ||
            part.lengthBytes > 2147483648 || !/^[A-Fa-f0-9]{64}$/.test(part.sha256) ||
            part.localPath !== "C:\\ProgramData\\OscarLR\\" + job + "\\collected\\" + part.name ||
            /[^A-Za-z0-9_.-]/.test(part.name)) throw Error("OriginalPartRejected");
        if (stem !== null && stem !== match[1]) throw Error("OriginalCaseMismatch");
        stem = match[1];
        names[part.name] = true;
    });
    return value;
}

function validateOscarStage(value, original, job, device, partNumber) {
    if (!value || value.jobId !== job || String(value.device).toLowerCase() !== device.toLowerCase() ||
        value.part !== partNumber || value.state !== "ChunksStaged" || value.originalHashVerified !== true ||
        value.originalName !== original.name || value.originalLengthBytes !== original.lengthBytes ||
        String(value.originalSha256).toLowerCase() !== original.sha256.toLowerCase() ||
        !Array.isArray(value.chunks) || value.chunks.length !== Math.ceil(original.lengthBytes / 134217728))
        throw Error("StageIdentityRejected");
    var offset = 0;
    value.chunks.forEach(function (chunk, index) {
        var expected = Math.min(134217728, original.lengthBytes - offset);
        var name = "part" + ("000" + partNumber).slice(-3) + ".chunk" + ("000" + index).slice(-3) + ".bin";
        if (chunk.index !== index || chunk.offsetBytes !== offset || chunk.lengthBytes !== expected ||
            !/^[A-Fa-f0-9]{64}$/.test(chunk.sha256) ||
            chunk.localPath !== "C:\\ProgramData\\OscarLR\\" + job + "\\transport128\\" + name)
            throw Error("ChunkManifestRejected");
        offset += expected;
    });
    if (offset !== original.lengthBytes) throw Error("ChunkCoverageRejected");
    return value;
}
