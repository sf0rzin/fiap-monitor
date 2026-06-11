using System.Configuration;
using System.IO;
using System.Text;
using System.Web.Mvc;
using Monitoria.Web.Data;
using Newtonsoft.Json.Linq;

namespace Monitoria.Web.Controllers
{
    // Fila outbound do back para o SERVIDOR-RELAY (pull-only).
    // O monitor nunca fala aqui; só o relay, autenticado por segredo compartilhado (mTLS em prod).
    public class RelayController : Controller
    {
        // O relay PUXA os comandos pendentes (marca como enviado).
        [HttpGet]
        public ActionResult Fila()
        {
            if (!RelayAutorizado()) return new HttpStatusCodeResult(401, "relay nao autorizado");
            var relayId = Request.Headers["X-Relay-Id"]; // cada relay puxa só a fila da sua sala
            return Json(ComandoRepo.Fila(relayId), JsonRequestBehavior.AllowGet);
        }

        // O relay confirma a execução.
        [HttpPost]
        public ActionResult Ack()
        {
            if (!RelayAutorizado()) return new HttpStatusCodeResult(401, "relay nao autorizado");

            string raw;
            Request.InputStream.Position = 0;
            using (var sr = new StreamReader(Request.InputStream, Encoding.UTF8))
                raw = sr.ReadToEnd();

            JObject j;
            try { j = JObject.Parse(raw); }
            catch { Response.StatusCode = 400; return Json(new { ok = false }); }

            ComandoRepo.Ack((long)j["id"], (string)j["status"], (j["resultado"] ?? new JObject()).ToString());
            return Json(new { ok = true });
        }

        private bool RelayAutorizado()
        {
            var secret = ConfigurationManager.AppSettings["FIAP_RELAY_SECRET"] ?? "";
            var got = Request.Headers["X-Relay-Secret"] ?? "";
            return secret.Length > 0 && got == secret;
        }
    }
}
