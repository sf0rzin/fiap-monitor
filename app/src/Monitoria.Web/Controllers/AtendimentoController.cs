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
            if (ChamadoRepo.Assumir(id, MonitorAtual.Id, MonitorAtual.Nome))
            {
                // o aluno vê na hora quem assumiu (mensagem de sistema via SignalR)
                var m = ChamadoRepo.AddMensagem(id, MonitorAtual.Id, "Sistema", "sistema",
                    MonitorAtual.Nome + " assumiu seu atendimento e já vai te ajudar.");
                ChatHub.Propagar(id, new { autorNome = m.AutorNome, autorPapel = m.AutorPapel, corpo = m.Corpo, enviadaEm = m.EnviadaEm.ToString("HH:mm") });
            }
            else
            {
                TempData["flash"] = "Esse chamado já foi assumido por outro monitor.";
            }
            return RedirectToAction("Chat", new { id });
        }

        public ActionResult Chat(long id)
        {
            var d = ChamadoRepo.PorId(id);
            if (d == null) return HttpNotFound();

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
            TempData["flash"] = "Chamado resolvido.";
            return RedirectToAction("Index");
        }

        [HttpPost]
        public ActionResult Encaminhar(long id)
        {
            ChamadoRepo.Encaminhar(id, MonitorAtual.Id);
            TempData["flash"] = "Encaminhado ao Suporte (Movidesk).";
            return RedirectToAction("Chat", new { id });
        }

        // Ações de "resolver remoto" — integram M1 (chat) com M2 (sala). Registram uma
        // mensagem de SISTEMA no chat (propagada via SignalR) para os dois lados verem.
        [HttpPost]
        public ActionResult Acao(long id, string tipo, string rm, int? pc)
        {
            var d = ChamadoRepo.PorId(id);
            if (d == null) return HttpNotFound();

            var alvoRm = string.IsNullOrWhiteSpace(rm) ? "" : " (RM " + rm.Trim() + ")";
            string texto;
            switch (tipo)
            {
                case "wol":
                    int maq = pc ?? 100; // ex.: PC do professor = 100
                    ComandoRepo.EnfileirarParaMaquina(d.Chamado.SalaNumero, maq, "wol", MonitorAtual.Id);
                    texto = "Comando de ligar (WoL) enviado para o PC ." + maq + " da sala " + d.Chamado.SalaNumero + ".";
                    break;
                case "desbloquear":
                    texto = "Conta desbloqueada" + alvoRm + ".";
                    break;
                case "resetar":
                    texto = "Senha resetada" + alvoRm + " — peça para logar com a senha padrão e trocar depois.";
                    break;
                default:
                    return new HttpStatusCodeResult(400);
            }

            var m = ChamadoRepo.AddMensagem(id, MonitorAtual.Id, "Sistema", "sistema", texto);
            ChatHub.Propagar(id, new { autorNome = m.AutorNome, autorPapel = m.AutorPapel, corpo = m.Corpo, enviadaEm = m.EnviadaEm.ToString("HH:mm") });
            return RedirectToAction("Chat", new { id });
        }

        // Consulta de aluno por RM — mock determinístico (não há AD/diretório real na demo).
        [HttpPost]
        public ActionResult Consultar(string rm)
        {
            rm = (rm ?? "").Trim();
            if (rm.Length == 0) return Json(new { ok = false, erro = "Informe o RM." });
            return Json(new { ok = true, rm, nome = "Aluno RM" + rm, status = "conta ativa", ultimoAcesso = "hoje, 08:42" });
        }
    }
}
