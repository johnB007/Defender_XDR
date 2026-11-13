// CDP transport derived from the isolated Edge exporter command framing.
// Request headers are deliberately never accessed or retained in event queues.
using System;
using System.Collections.Generic;
using System.IO;
using System.Net.WebSockets;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Threading;

namespace MdeHashExplorer {
    public sealed class CdpClient : IDisposable {
        private readonly ClientWebSocket socket = new ClientWebSocket();
        private readonly Queue<string> events = new Queue<string>();
        private readonly HashSet<string> tracked = new HashSet<string>();
        private string portal = "", resource = "", sample = "", target = "";
        private int id;
        public void Configure(string portalOrigin, string resourceOrigin, string sampleHash, string targetHash) {
            if (!Regex.IsMatch(sampleHash, "^(?:[a-f0-9]{40}|[a-f0-9]{64})$") ||
                !Regex.IsMatch(targetHash, "^(?:[a-f0-9]{40}|[a-f0-9]{64})$"))
                throw new InvalidOperationException("Invalid capture hash.");
            portal = portalOrigin; resource = resourceOrigin; sample = sampleHash; target = targetHash;
            events.Clear(); tracked.Clear();
        }
        public void Connect(string url) {
            using (var limit = new CancellationTokenSource(30000))
                socket.ConnectAsync(new Uri(url), limit.Token).GetAwaiter().GetResult();
        }
        private static string Text(JsonElement obj, string key) {
            JsonElement value;
            return obj.TryGetProperty(key, out value) && value.ValueKind == JsonValueKind.String ? value.GetString() : "";
        }
        private bool FileUrl(string url) {
            return url == resource + "/api/files/" + sample || url == resource + "/api/files/" + target;
        }
        private bool ProxyUrl(string url) {
            Uri u;
            return Uri.TryCreate(url, UriKind.Absolute, out u) && u.GetLeftPart(UriPartial.Authority) == portal &&
                u.UserInfo == "" && u.Query == "" && u.Fragment == "" &&
                Regex.IsMatch(u.AbsolutePath, "^/(?:[A-Za-z][A-Za-z0-9_-]{0,47}|[0-9]{1,8})(?:/(?:[A-Za-z][A-Za-z0-9_-]{0,47}|[0-9]{1,8}))*$") &&
                !Regex.IsMatch(u.AbsolutePath, "auth|token|login|signin|logout|secret|password|credential", RegexOptions.IgnoreCase);
        }
        private bool Envelope(string body) {
            if (body.Length > 16384) return false;
            try {
                using (var json = JsonDocument.Parse(body)) {
                    if (json.RootElement.ValueKind != JsonValueKind.Object) return false;
                    string method = "", url = ""; int count = 0;
                    foreach (var p in json.RootElement.EnumerateObject()) {
                        count++;
                        if (p.Value.ValueKind != JsonValueKind.String) return false;
                        if (p.Name == "method" && method == "") method = p.Value.GetString();
                        else if ((p.Name == "url" || p.Name == "path") && url == "") url = p.Value.GetString();
                        else return false;
                    }
                    return count == 2 && method == "GET" && (FileUrl(url) ||
                        url == "/api/files/" + sample || url == "/api/files/" + target);
                }
            } catch { return false; }
        }
        // Public so synthetic fixtures can exercise the exact production projector.
        // The raw protocol message is not stored. Only bounded safe metadata survives.
        public void Observe(string message) {
            if (sample == "") return;
            using (var json = JsonDocument.Parse(message)) {
                var root = json.RootElement;
                string method = Text(root, "method");
                JsonElement p;
                if (!root.TryGetProperty("params", out p)) return;
                string requestId = Text(p, "requestId");
                var e = new Dictionary<string, object> { ["kind"] = method, ["requestId"] = requestId };
                if (method == "Network.requestWillBeSent" || method == "Fetch.requestPaused") {
                    JsonElement request;
                    if (!p.TryGetProperty("request", out request)) return;
                    string url = Text(request, "url"), verb = Text(request, "method");
                    string body = Text(request, "postData");
                    JsonElement hasPost;
                    bool hasBody = body != "" || request.TryGetProperty("postDataEntries", out _) ||
                        (request.TryGetProperty("hasPostData", out hasPost) && hasPost.ValueKind == JsonValueKind.True);
                    bool safe = (verb == "GET" && FileUrl(url) && !hasBody) ||
                        (verb == "POST" && ProxyUrl(url) && Envelope(body));
                    if (method == "Network.requestWillBeSent" && !safe && !tracked.Contains(requestId)) return;
                    if (safe && method == "Network.requestWillBeSent" && tracked.Count < 16) tracked.Add(requestId);
                    e["url"] = safe || method == "Fetch.requestPaused" ? url : "";
                    e["method"] = verb; e["safe"] = safe;
                    e["redirect"] = p.TryGetProperty("redirectResponse", out _) ||
                        p.TryGetProperty("redirectedRequestId", out _);
                    if (safe && verb == "POST") e["postData"] = body;
                    if (method == "Fetch.requestPaused") {
                        string networkId = Text(p, "networkId");
                        e["networkId"] = networkId;
                        if (safe && networkId != "" && tracked.Count < 16) tracked.Add(networkId);
                        e["responseStage"] = p.TryGetProperty("responseStatusCode", out _) ||
                            p.TryGetProperty("responseErrorReason", out _);
                    }
                } else if (method == "Network.responseReceived" && tracked.Contains(requestId)) {
                    JsonElement response;
                    if (!p.TryGetProperty("response", out response)) return;
                    e["status"] = response.GetProperty("status").GetDouble();
                    e["mimeType"] = Text(response, "mimeType");
                    string responseUrl = Text(response, "url");
                    e["url"] = FileUrl(responseUrl) || ProxyUrl(responseUrl) ? responseUrl : "";
                    // Only this server response field is consulted. No request headers.
                    JsonElement headers, retry;
                    if (response.TryGetProperty("headers", out headers) &&
                        (headers.TryGetProperty("Retry-After", out retry) || headers.TryGetProperty("retry-after", out retry)))
                        e["retryAfter"] = retry.ToString();
                } else if (method == "Network.loadingFinished" && tracked.Contains(requestId)) {
                    JsonElement size;
                    e["bytes"] = p.TryGetProperty("encodedDataLength", out size) ? size.GetDouble() : 0;
                } else if (method == "Network.loadingFailed" && tracked.Contains(requestId)) {
                    e["failed"] = true;
                } else return;
                if (events.Count >= 128) throw new IOException("Bounded capture queue overflow.");
                events.Enqueue(JsonSerializer.Serialize(e));
            }
        }
        public string[] Drain() { var result = events.ToArray(); events.Clear(); return result; }
        public string Call(string method, string parameters) {
            using (var limit = new CancellationTokenSource(30000)) {
                int current = ++id;
                byte[] bytes = Encoding.UTF8.GetBytes("{\"id\":" + current + ",\"method\":" +
                    JsonSerializer.Serialize(method) + ",\"params\":" + parameters + "}");
                socket.SendAsync(new ArraySegment<byte>(bytes), WebSocketMessageType.Text, true,
                    limit.Token).GetAwaiter().GetResult();
                byte[] buffer = new byte[65536];
                while (true) {
                    using (var stream = new MemoryStream()) {
                        WebSocketReceiveResult result;
                        do {
                            result = socket.ReceiveAsync(new ArraySegment<byte>(buffer), limit.Token).GetAwaiter().GetResult();
                            if (result.MessageType == WebSocketMessageType.Close) throw new IOException("Browser closed.");
                            if (stream.Length + result.Count > 33554432) throw new IOException("DevTools message exceeds bound.");
                            stream.Write(buffer, 0, result.Count);
                        } while (!result.EndOfMessage);
                        string message = Encoding.UTF8.GetString(stream.ToArray());
                        using (var json = JsonDocument.Parse(message)) {
                            JsonElement value;
                            if (json.RootElement.TryGetProperty("id", out value) && value.GetInt32() == current)
                                return message;
                        }
                        Observe(message);
                    }
                }
            }
        }
        public void Dispose() { socket.Abort(); socket.Dispose(); events.Clear(); tracked.Clear(); }
    }
}
