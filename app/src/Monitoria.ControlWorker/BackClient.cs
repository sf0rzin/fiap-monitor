using System.Net.Http;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using Monitoria.SalaControl;

namespace Monitoria.ControlWorker
{
    /// <summary>
    /// Cliente do back (intranet) — vive no worker porque só o servidor de controle
    /// CHAMA o back (o intranet é o servidor, não fala consigo mesmo).
    ///   - POST /Health/Report (assinado HMAC) — reporta saúde em nome do PC;
    ///   - GET  /Relay/Fila  — puxa comandos pendentes (pull-only, escopado por relay);
    ///   - POST /Relay/Ack   — confirma execução.
    /// snake_case via naming policy -> nomes JSON batem com o HealthController.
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

        /// <summary>Reporta a saúde de um PC. A assinatura cobre EXATAMENTE os bytes enviados.</summary>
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

        /// <summary>Puxa a fila de comandos. Escopada por relay (X-Relay-Id).</summary>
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

        /// <summary>Confirma a execução de um comando.</summary>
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
