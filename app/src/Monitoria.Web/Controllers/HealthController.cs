using System.Configuration;
using System.IO;
using System.Text;
using System.Web.Mvc;
using Monitoria.SalaControl;
using Monitoria.Web.Data;
using Newtonsoft.Json.Linq;

namespace Monitoria.Web.Controllers
{
    // Health-report ingestion with layered validation: HMAC, source IP, persistence,
    // and inventory comparison.
    public class HealthController : Controller
    {
        [HttpPost]
        public ActionResult Report()
        {
            // Read the raw body before parsing because the signature covers these bytes.
            string raw;
            Request.InputStream.Position = 0;
            using (var sr = new StreamReader(Request.InputStream, Encoding.UTF8))
                raw = sr.ReadToEnd();

            // 1. Validate HMAC-SHA256 over the raw body.
            var secret = ConfigurationManager.AppSettings["FIAP_HC_SECRET"] ?? "";
            var assinatura = Request.Headers["X-FIAP-Signature"] ?? "";
            // Use the same shared HMAC implementation as the worker.
            var esperado = "sha256=" + Hmac.Sha256Hex(secret, raw);
            if (!IguaisConstante(assinatura, esperado))
                return Codigo(401, "invalid signature");

            // 2. Validate source IP; local development requests are allowed.
            var ipOrigem = Request.UserHostAddress;
            if (!Request.IsLocal && !HealthRepo.IpPermitido(ipOrigem))
                return Codigo(403, "source IP is outside the allowed network");

            // 3. Parse and persist the report.
            JObject j;
            try { j = JObject.Parse(raw); }
            catch { return Codigo(400, "invalid JSON"); }

            var r = HealthRepo.Registrar(j, ipOrigem);
            if (r == null) return Codigo(404, "unknown computer");

            return Json(new { ok = true, next_in_s = 300, alerta = r.Alerta });
        }

        private ActionResult Codigo(int code, string msg)
        {
            Response.StatusCode = code;
            return Json(new { ok = false, erro = msg });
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
