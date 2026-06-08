using System.Web.Mvc;
using Monitoria.Web.Auth;
using Monitoria.Web.Data;
using Monitoria.Web.Hubs;

namespace Monitoria.Web.Controllers
{
    // Lado do MONITOR: fila por andar, assumir, chat, resolver, encaminhar.
    public class AtendimentoController : Controller
    {
        public ActionResult Index()
        {
            var fila = ChamadoRepo.FilaPorAndar(MonitorAtual.Andar, true);
            ViewBag.Andar = MonitorAtual.Andar;
            ViewBag.Monitor = MonitorAtual.Nome;
            return View(fila);
        }

        [HttpPost]
        public ActionResult Assumir(long id)
        {
            if (!ChamadoRepo.Assumir(id, MonitorAtual.Id, MonitorAtual.Nome))
                TempData["flash"] = "Esse chamado já foi assumido por outro monitor.";
            return RedirectToAction("Chat", new { id });
        }

        public ActionResult Chat(long id)
        {
            var d = ChamadoRepo.PorId(id);
            if (d == null) return HttpNotFound();
            if (!MonitorAtual.Coordenador && d.Chamado.AndarNumero != MonitorAtual.Andar)
                return new HttpStatusCodeResult(403, "Chamado fora do seu andar");

            ViewBag.Papel = "monitor";
            ViewBag.AutorNome = MonitorAtual.Nome;
            ViewBag.SendUrl = Url.Action("Enviar");
            return View(d);
        }

        [HttpPost]
        public ActionResult Enviar(long id, string corpo)
        {
            if (string.IsNullOrWhiteSpace(corpo)) return new HttpStatusCodeResult(400);
            var m = ChamadoRepo.AddMensagem(id, MonitorAtual.Id, MonitorAtual.Nome, "monitor", corpo.Trim());
            ChatHub.Propagar(id, new { autorNome = m.AutorNome, autorPapel = m.AutorPapel, corpo = m.Corpo, enviadaEm = m.EnviadaEm.ToString("HH:mm") });
            return Json(new { ok = true });
        }

        [HttpPost]
        public ActionResult Resolver(long id)
        {
            ChamadoRepo.Resolver(id, MonitorAtual.Id);
            TempData["flash"] = "Chamado resolvido. ✅";
            return RedirectToAction("Index");
        }

        [HttpPost]
        public ActionResult Encaminhar(long id)
        {
            ChamadoRepo.Encaminhar(id, MonitorAtual.Id);
            TempData["flash"] = "Encaminhado ao Suporte (Movidesk).";
            return RedirectToAction("Chat", new { id });
        }
    }
}
