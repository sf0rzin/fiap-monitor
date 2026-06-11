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
    // Lado do MONITOR: fila por andar, assumir, chat, resolver, encaminhar.
    public class AtendimentoController : Controller
    {
        public ActionResult Index(int? andar)
        {
            // Andar 2 é o real (rodando na AWS); os outros são mock pra mostrar volume.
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

        // Chamados mockados de outros andares (Id = 0 => somente leitura na fila).
        private static List<ChamadoItem> MockOutrosAndares()
        {
            var t = DateTime.Now;
            return new List<ChamadoItem>
            {
                new ChamadoItem { Id = 0, Codigo = "CHM-301", SolicitanteNome = "Bruno Alves",  SalaNumero = 301, AndarNumero = 3, Titulo = "Sem acesso à internet", Categoria = "Sem acesso à internet", Prioridade = "media", Status = "aberto",          AbertoEm = t.AddMinutes(-4) },
                new ChamadoItem { Id = 0, Codigo = "CHM-302", SolicitanteNome = "Carla Dias",   SalaNumero = 305, AndarNumero = 3, Titulo = "Projetor não liga",      Categoria = "Projetor / TV",         Prioridade = "media", Status = "em_atendimento", MonitorNome = "Monitor do 3º Andar", AbertoEm = t.AddMinutes(-12) },
                new ChamadoItem { Id = 0, Codigo = "CHM-401", SolicitanteNome = "Prof. Lima",   SalaNumero = 402, AndarNumero = 4, Titulo = "Conta bloqueada",        Categoria = "Conta bloqueada",       Prioridade = "alta",  Status = "aberto",          AbertoEm = t.AddMinutes(-2) },
                new ChamadoItem { Id = 0, Codigo = "CHM-402", SolicitanteNome = "Diego Souza",  SalaNumero = 410, AndarNumero = 4, Titulo = "Ar-condicionado",        Categoria = "Ar-condicionado",       Prioridade = "baixa", Status = "aberto",          AbertoEm = t.AddMinutes(-20) },
                new ChamadoItem { Id = 0, Codigo = "CHM-101", SolicitanteNome = "Ana Paula",    SalaNumero = 105, AndarNumero = 1, Titulo = "Esqueci a senha",        Categoria = "Esqueci a senha",       Prioridade = "alta",  Status = "aberto",          AbertoEm = t.AddMinutes(-7) },
                new ChamadoItem { Id = 0, Codigo = "CHM-501", SolicitanteNome = "Prof. Rocha",  SalaNumero = 503, AndarNumero = 5, Titulo = "Mouse sem funcionar",    Categoria = "Periférico (mouse/teclado)", Prioridade = "baixa", Status = "resolvido", MonitorNome = "Monitor do 5º Andar", AbertoEm = t.AddMinutes(-35) },
            };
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
            // fecha o chat do aluno/professor em tempo real (mensagem + evento de encerramento)
            var m = ChamadoRepo.AddMensagem(id, MonitorAtual.Id, "Sistema", "sistema", "Atendimento encerrado pelo monitor. Obrigado!");
            ChatHub.Propagar(id, new { autorNome = m.AutorNome, autorPapel = m.AutorPapel, corpo = m.Corpo, enviadaEm = m.EnviadaEm.ToString("HH:mm") });
            ChatHub.Encerrar(id);
            TempData["flash"] = "Chamado resolvido.";
            return RedirectToAction("Index");
        }

        [HttpPost]
        public ActionResult Encaminhar(long id)
        {
            ChamadoRepo.Encaminhar(id, MonitorAtual.Id);
            TempData["flash"] = "Chamado encaminhado ao Suporte.";
            return RedirectToAction("Index", "Suporte");
        }

        // Ações de "resolver remoto" — integram M1 (chat) com M2 (sala). Registram uma
        // mensagem de SISTEMA no chat (propagada via SignalR) para os dois lados verem.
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
                    int maq = pc ?? 100; // ex.: PC do professor = 100
                    ComandoRepo.EnfileirarParaMaquina(d.Chamado.SalaNumero, maq, "wol", MonitorAtual.Id);
                    texto = "Comando de ligar (WoL) enviado para o PC ." + maq + " da sala " + d.Chamado.SalaNumero + ".";
                    break;
                case "desbloquear":
                    texto = "Conta desbloqueada" + alvoRm + ".";
                    break;
                case "resetar":
                    senha = GerarSenhaTemp();
                    texto = "Senha resetada" + alvoRm + ".";
                    break;
                default:
                    return new HttpStatusCodeResult(400);
            }

            var m = ChamadoRepo.AddMensagem(id, MonitorAtual.Id, "Sistema", "sistema", texto);
            ChatHub.Propagar(id, new { autorNome = m.AutorNome, autorPapel = m.AutorPapel, corpo = m.Corpo, enviadaEm = m.EnviadaEm.ToString("HH:mm") });

            // wol vem de form (recarrega); resetar/desbloquear vêm por AJAX (mostram a senha no dialog).
            if (tipo == "wol") return RedirectToAction("Chat", new { id });
            return Json(new { ok = true, senha });
        }

        private static readonly Random _rng = new Random();
        private static string GerarSenhaTemp()
        {
            const string chars = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789";
            var sb = new System.Text.StringBuilder("Fiap@");
            for (int i = 0; i < 6; i++) sb.Append(chars[_rng.Next(chars.Length)]);
            return sb.ToString();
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
