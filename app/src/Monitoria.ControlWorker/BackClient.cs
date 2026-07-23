using System.Net.Http;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using Monitoria.SalaControl;

namespace Monitoria.ControlWorker
{
    /// <summary>
    /// Back-end client owned by the control worker. Only the control server calls the
    /// intranet: POST /Health/Report submits signed health, GET /Relay/Fila pulls scoped
    /// commands, and POST /Relay/Ack confirms execution. The naming policy matches the
    /// snake_case JSON contract expected by HealthController.
    /// </summary>
    public sealed class BackClient
    {
        private static readonly JsonSerializerOptions J = new JsonSerializerOptions
        {
            PropertyNamingPolicy = JsonNamingPolicy.SnakeCaseLower,
            PropertyNameCaseInsensitive = true,
            DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull
        };

        private readonly HttpClient _http;
        private readonly string _baseUrl;
        private readonly string _hcSecret;
        private readonly string _relaySecret;
        private readonly string _relayId;

        public BackClient(HttpClient http, string baseUrl, string hcSecret, string relaySecret, string relayId = null)
        {
            _http = http;
            _baseUrl = baseUrl.TrimEnd('/');
            _hcSecret = hcSecret ?? "";
            _relaySecret = relaySecret ?? "";
            _relayId = relayId;
        }

        /// <summary>Reports computer health. The signature covers the exact bytes sent.</summary>
        public async Task<string> ReportarSaudeAsync(SaudePc saude)
        {
            var body = JsonSerializer.Serialize(saude, J);
            var sig = "sha256=" + Hmac.Sha256Hex(_hcSecret, body);

            var req = new HttpRequestMessage(HttpMethod.Post, _baseUrl + "/Health/Report")
            {
                Content = new StringContent(body, Encoding.UTF8, "application/json")
            };
            req.Headers.TryAddWithoutValidation("X-FIAP-Signature", sig);

            using var resp = await _http.SendAsync(req).ConfigureAwait(false);
            var txt = await resp.Content.ReadAsStringAsync().ConfigureAwait(false);
            return (int)resp.StatusCode + " " + txt;
        }

        /// <summary>Pulls commands scoped by the X-Relay-Id header.</summary>
        public async Task<List<ComandoRelay>> PuxarFilaAsync()
        {
            var req = new HttpRequestMessage(HttpMethod.Get, _baseUrl + "/Relay/Fila");
            req.Headers.TryAddWithoutValidation("X-Relay-Secret", _relaySecret);
            if (!string.IsNullOrEmpty(_relayId))
                req.Headers.TryAddWithoutValidation("X-Relay-Id", _relayId);

            using var resp = await _http.SendAsync(req).ConfigureAwait(false);
            var txt = await resp.Content.ReadAsStringAsync().ConfigureAwait(false);
            if (string.IsNullOrWhiteSpace(txt) || txt == "[]") return new List<ComandoRelay>();
            var trimmed = txt.TrimStart();
            if (trimmed.StartsWith("{"))
            {
                var um = JsonSerializer.Deserialize<ComandoRelay>(txt, J);
                return um != null ? new List<ComandoRelay> { um } : new List<ComandoRelay>();
            }
            return JsonSerializer.Deserialize<List<ComandoRelay>>(txt, J) ?? new List<ComandoRelay>();
        }

        /// <summary>Acknowledges command execution.</summary>
        public async Task AckAsync(long id, string status, object resultado)
        {
            var payload = JsonSerializer.Serialize(new { id, status, resultado }, J);
            var req = new HttpRequestMessage(HttpMethod.Post, _baseUrl + "/Relay/Ack")
            {
                Content = new StringContent(payload, Encoding.UTF8, "application/json")
            };
            req.Headers.TryAddWithoutValidation("X-Relay-Secret", _relaySecret);
            using var resp = await _http.SendAsync(req).ConfigureAwait(false);
            await resp.Content.ReadAsStringAsync().ConfigureAwait(false);
        }
    }
}
