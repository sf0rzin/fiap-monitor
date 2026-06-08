using System.Configuration;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Web.Mvc;
using Monitoria.Web.Data;
using Newtonsoft.Json.Linq;

namespace Monitoria.Web.Controllers
{
    // Ingestão de health dos PCs (agente PowerShell no boot).
    // Validação em camadas: HMAC (peso principal) -> IP de origem (complementar) -> persiste + diff de furto.
    public class HealthController : Controller
    {
        [HttpPost]
        public ActionResult Report()
        {
            // Lê o corpo BRUTO antes de qualquer parse (a assinatura é sobre esses bytes).
            string raw;
            Request.InputStream.Position = 0;
            using (var sr = new StreamReader(Request.InputStream, Encoding.UTF8))
                raw = sr.ReadToEnd();

            // 1) HMAC-SHA256 sobre o corpo bruto.
            var secret = ConfigurationManager.AppSettings["FIAP_HC_SECRET"] ?? "";
            var assinatura = Request.Headers["X-FIAP-Signature"] ?? "";
            var esperado = "sha256=" + HmacHex(secret, raw);
            if (!IguaisConstante(assinatura, esperado))
                return Codigo(401, "assinatura invalida");

            // 2) IP de origem no netblock FIAP (complementar; em dev local, aceita).
            var ipOrigem = Request.UserHostAddress;
            if (!Request.IsLocal && !HealthRepo.IpPermitido(ipOrigem))
                return Codigo(403, "ip fora do netblock");

            // 3) Processa.
            JObject j;
            try { j = JObject.Parse(raw); }
            catch { return Codigo(400, "json invalido"); }

            var r = HealthRepo.Registrar(j, ipOrigem);
            if (r == null) return Codigo(404, "maquina desconhecida");

            return Json(new { ok = true, next_in_s = 300, alerta = r.Alerta });
        }

        private ActionResult Codigo(int code, string msg)
        {
            Response.StatusCode = code;
            return Json(new { ok = false, erro = msg });
        }

        private static string HmacHex(string secret, string body)
        {
            using (var h = new HMACSHA256(Encoding.UTF8.GetBytes(secret)))
            {
                var hash = h.ComputeHash(Encoding.UTF8.GetBytes(body));
                var sb = new StringBuilder(hash.Length * 2);
                foreach (var b in hash) sb.Append(b.ToString("x2"));
                return sb.ToString();
            }
        }

        private static bool IguaisConstante(string a, string b)
        {
            if (a == null || b == null || a.Length != b.Length) return false;
            int diff = 0;
            for (int i = 0; i < a.Length; i++) diff |= a[i] ^ b[i];
            return diff == 0;
        }
    }
}
