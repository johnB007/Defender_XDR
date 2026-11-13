"""Verify an original archive by streaming a private copied MDE transport."""

import argparse
import gzip
import hashlib
import io
import json
import re
import subprocess
import urllib.parse
import urllib.request


class TransportReader(io.RawIOBase):
    def __init__(self, response):
        super().__init__()
        self.response = response
        self.sha256 = hashlib.sha256()
        self.length = 0

    def readable(self):
        return True

    def readinto(self, buffer):
        data = self.response.read(len(buffer))
        buffer[:len(data)] = data
        self.sha256.update(data)
        self.length += len(data)
        return len(data)


def verify(response, expected_bytes, expected_sha256):
    transport = TransportReader(response)
    buffered = io.BufferedReader(transport)
    wrapped = buffered.peek(2).startswith(b"\x1f\x8b")
    original = gzip.GzipFile(fileobj=buffered) if wrapped else buffered
    digest = hashlib.sha256()
    length = 0
    while True:
        chunk = original.read(min(1024 * 1024, expected_bytes - length + 1))
        if not chunk:
            break
        length += len(chunk)
        if length > expected_bytes:
            raise ValueError("Decoded original exceeds the approved manifest length.")
        digest.update(chunk)
    if length != expected_bytes or digest.hexdigest().lower() != expected_sha256.lower():
        raise ValueError("Original archive length or SHA256 does not match the approved manifest.")
    return {
        "verified": True,
        "gzipTransport": wrapped,
        "transportBytes": transport.length,
        "transportSha256": transport.sha256.hexdigest(),
        "originalBytes": length,
        "originalSha256": digest.hexdigest(),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--account", required=True)
    parser.add_argument("--container", default="oscar-direct-copy")
    parser.add_argument("--action-id", required=True)
    parser.add_argument("--command-index", type=int, default=0)
    parser.add_argument("--expected-bytes", type=int, required=True)
    parser.add_argument("--expected-sha256", required=True)
    parser.add_argument("--python", default=r"C:\Program Files\Microsoft SDKs\Azure\CLI2\python.exe")
    args = parser.parse_args()
    if not re.fullmatch(r"[a-z0-9]{3,24}", args.account):
        parser.error("Invalid storage account.")
    if not re.fullmatch(r"[a-z0-9][a-z0-9-]{1,61}[a-z0-9]", args.container):
        parser.error("Invalid container.")
    if not re.fullmatch(r"[0-9a-fA-F-]{36}", args.action_id):
        parser.error("Invalid action ID.")
    if not 0 <= args.command_index <= 24 or args.expected_bytes <= 0:
        parser.error("Invalid command index or manifest length.")
    if not re.fullmatch(r"[0-9a-fA-F]{64}", args.expected_sha256):
        parser.error("Invalid manifest SHA256.")
    result = subprocess.run(
        [args.python, "-IBm", "azure.cli", "account", "get-access-token",
         "--resource", "https://storage.azure.com/", "-o", "json"],
        capture_output=True, text=True, check=True,
    )
    token = json.loads(result.stdout)["accessToken"]
    blob = urllib.parse.quote(f"{args.action_id}/{args.command_index}.mde-download", safe="/")
    uri = f"https://{args.account}.blob.core.windows.net/{args.container}/{blob}"
    request = urllib.request.Request(uri, headers={
        "Authorization": f"Bearer {token}",
        "x-ms-version": "2023-11-03",
        "Accept-Encoding": "identity",
    })
    with urllib.request.urlopen(request, timeout=120) as response:
        if response.status != 200:
            raise RuntimeError(f"Expected full Blob readback, received HTTP {response.status}.")
        proof = verify(response, args.expected_bytes, args.expected_sha256)
    proof["actionId"] = args.action_id
    print(json.dumps(proof))


if __name__ == "__main__":
    main()
