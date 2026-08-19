using System;
using System.Collections.Generic;
using System.Linq;
using System.Web.Mvc;
using Monitoria.Web.Auth;
using Monitoria.Web.Data;
using Monitoria.Web.Hubs;
using Monitoria.Web.Models;

namespace Monitoria.Web.Controllers
{
    // Monitor flow: floor queue, ownership, chat, resolution, and escalation.
    public class AtendimentoController : Controller
    {
        public ActionResult Index(int? andar)
        {
            // Floor 2 is live in AWS; the other floors provide read-only demo volume.
            var fila = new List<ChamadoItem>();
            fila.AddRange(ChamadoRepo.FilaPorAndar(MonitorAtual.Andar, true));
            fila.AddRange(MockOutrosAndares());
            if (andar.HasValue) fila = fila.Where(c => c.AndarNumero == andar.Value).ToList();
            fila = fila.OrderByDescending(c => c.Status == "aberto")
                       .ThenBy(c => c.AbertoEm).ToList();

            ViewBag.Andar = MonitorAtual.Andar;
            ViewBag.AndarFiltro = andar;
            ViewBag.Monitor = MonitorAtual.Nome;
            return View(fila);
        }

        // Requests from other floors use Id 0 and remain read-only in the queue.
        private static List<ChamadoItem> MockOutrosAndares()
        {
            var t = DateTime.Now;
            return new List<ChamadoItem>
            {
                new ChamadoItem { Id = 0, Codigo = "CHM-301", SolicitanteNome = "Bruno Alves", SalaNumero = 301, AndarNumero = 3, Titulo = "No internet access", Categoria = "No internet access", Prioridade = "media", Status = "aberto", AbertoEm = t.AddMinutes(-4) },
                new ChamadoItem { Id = 0, Codigo = "CHM-302", SolicitanteNome = "Carla Dias", SalaNumero = 305, AndarNumero = 3, Titulo = "Projector will not turn on", Categoria = "Projector / TV", Prioridade = "media", Status = "em_atendimento", MonitorNome = "Floor 3 monitor", AbertoEm = t.AddMinutes(-12) },
                new ChamadoItem { Id = 0, Codigo = "CHM-401", SolicitanteNome = "Prof. Lima", SalaNumero = 402, AndarNumero = 4, Titulo = "Account locked", Categoria = "Account locked", Prioridade = "alta", Status = "aberto", AbertoEm = t.AddMinutes(-2) },
                new ChamadoItem { Id = 0, Codigo = "CHM-402", SolicitanteNome = "Diego Souza", SalaNumero = 410, AndarNumero = 4, Titulo = "Air conditioning", Categoria = "Air conditioning", Prioridade = "baixa", Status = "aberto", AbertoEm = t.AddMinutes(-20) },
                new ChamadoItem { Id = 0, Codigo = "CHM-101", SolicitanteNome = "Ana Paula", SalaNumero = 105, AndarNumero = 1, Titulo = "Forgotten password", Categoria = "Forgotten password", Prioridade = "alta", Status = "aberto", AbertoEm = t.AddMinutes(-7) },
                new ChamadoItem { Id = 0, Codigo = "CHM-501", SolicitanteNome = "Prof. Rocha", SalaNumero = 503, AndarNumero = 5, Titulo = "Mouse not working", Categoria = "Peripheral device", Prioridade = "baixa", Status = "resolvido", MonitorNome = "Floor 5 monitor", AbertoEm = t.AddMinutes(-35) },
            };
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        public ActionResult Assumir(long id)
        {
            if (ChamadoRepo.Assumir(id, MonitorAtual.Id, MonitorAtual.Nome))
            {
                // Notify the student immediately through a SignalR system message.
                var m = ChamadoRepo.AddMensagem(id, MonitorAtual.Id, "System", "sistema",
                    MonitorAtual.Nome + " took ownership of your request and will help you shortly.");
                ChatHub.Propagar(id, new { autorNome = m.AutorNome, autorPapel = m.AutorPapel, corpo = m.Corpo, enviadaEm = m.EnviadaEm.ToString("HH:mm") });
            }
            else
            {
                TempData["flash"] = "Another monitor already took this request.";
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
        [ValidateAntiForgeryToken]
        public ActionResult Resolver(long id)
        {
            ChamadoRepo.Resolver(id, MonitorAtual.Id);
            // Close the public chat through a system message and real-time event.
            var m = ChamadoRepo.AddMensagem(id, MonitorAtual.Id, "System", "sistema", "The monitor closed this support session. Thank you!");
            ChatHub.Propagar(id, new { autorNome = m.AutorNome, autorPapel = m.AutorPapel, corpo = m.Corpo, enviadaEm = m.EnviadaEm.ToString("HH:mm") });
            ChatHub.Encerrar(id);
            TempData["flash"] = "Request resolved.";
            return RedirectToAction("Index");
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        public ActionResult Encaminhar(long id)
        {
            ChamadoRepo.Encaminhar(id, MonitorAtual.Id);
            TempData["flash"] = "Request escalated to IT support.";
            return RedirectToAction("Index", "Suporte");
        }

        // Remote actions connect the support flow to room control and write a SignalR
        // system message so both participants see the result.
        [HttpPost]
        public ActionResult Acao(long id, string tipo, string rm, int? pc)
        {
            var d = ChamadoRepo.PorId(id);
            if (d == null) return HttpNotFound();

            var alvoRm = string.IsNullOrWhiteSpace(rm) ? "" : " (RM " + rm.Trim() + ")";
            string texto; string senha = null;
            switch (tipo)
            {
                case "wol":
                    int maq = pc ?? 100; // The teacher computer uses number 100.
                    ComandoRepo.EnfileirarParaMaquina(d.Chamado.SalaNumero, maq, "wol", MonitorAtual.Id);
                    texto = "Wake-on-LAN command sent to computer ." + maq + " in room " + d.Chamado.SalaNumero + ".";
                    break;
                case "desbloquear":
                    texto = "Account unlocked" + alvoRm + ".";
                    break;
                case "resetar":
                    senha = GerarSenhaTemp();
                    texto = "Password reset" + alvoRm + ".";
                    break;
                default:
                    return new HttpStatusCodeResult(400);
            }

            var m = ChamadoRepo.AddMensagem(id, MonitorAtual.Id, "System", "sistema", texto);
            ChatHub.Propagar(id, new { autorNome = m.AutorNome, autorPapel = m.AutorPapel, corpo = m.Corpo, enviadaEm = m.EnviadaEm.ToString("HH:mm") });

            // The WoL form reloads the page; account actions use AJAX to show results inline.
            if (tipo == "wol") return RedirectToAction("Chat", new { id });
            return Json(new { ok = true, senha });
        }

        private static readonly System.Security.Cryptography.RNGCryptoServiceProvider _rng = new System.Security.Cryptography.RNGCryptoServiceProvider();
        private static string GerarSenhaTemp()
        {
            const string chars = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789";
            var sb = new System.Text.StringBuilder("Fiap@");
            byte[] buffer = new byte[4];
            for (int i = 0; i < 6; i++)
            {
                _rng.GetBytes(buffer);
                uint num = BitConverter.ToUInt32(buffer, 0);
                sb.Append(chars[(int)(num % (uint)chars.Length)]);
            }
            return sb.ToString();
        }

        // Deterministic student lookup because the demo has no real directory service.
        [HttpPost]
        public ActionResult Consultar(string rm)
        {
            rm = (rm ?? "").Trim();
            if (rm.Length == 0) return Json(new { ok = false, erro = "Enter the student ID." });
            return Json(new { ok = true, rm, nome = "Student " + rm, status = "active account", ultimoAcesso = "today, 08:42" });
        }
    }
}
