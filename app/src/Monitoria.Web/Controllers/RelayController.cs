using System.Configuration;
using System.IO;
using System.Text;
using System.Web.Mvc;
using Monitoria.SalaControl;
using Monitoria.Web.Data;
using Newtonsoft.Json.Linq;

namespace Monitoria.Web.Controllers
{
    // Pull-only outbound queue for the control relay. Browsers never call these endpoints;
    // only a relay authenticated by the shared secret does so. Production should use mTLS.
    public class RelayController : Controller
    {
        // Pull pending commands and mark them as sent.
        [HttpGet]
        public ActionResult Fila()
        {
            if (!RelayAutorizado()) return new HttpStatusCodeResult(401, "unauthorized relay");
            var relayId = Request.Headers["X-Relay-Id"]; // Each relay pulls only its room queue.
            return Json(ComandoRepo.Fila(relayId), JsonRequestBehavior.AllowGet);
        }

        // Acknowledge command execution.
        [HttpPost]
        public ActionResult Ack()
        {
            if (!RelayAutorizado()) return new HttpStatusCodeResult(401, "unauthorized relay");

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
            return secret.Length > 0 && Hmac.FixedTimeEquals(got, secret);
        }
    }
}
