using System;
using System.Collections.Generic;
using System.Linq;
using System.Web.Mvc;
using Monitoria.Web.Data;
using Monitoria.Web.Models;

namespace Monitoria.Web.Controllers
{
    // Filtered IT escalation queue across all floors.
    public class SuporteController : Controller
    {
        public ActionResult Index(int? andar, string status)
        {
            var lista = new List<ChamadoItem>();
            lista.AddRange(ChamadoRepo.FilaSuporte()); // Live escalated requests.
            lista.AddRange(MockSuporte());             // Read-only requests from other floors.
            if (andar.HasValue) lista = lista.Where(c => c.AndarNumero == andar.Value).ToList();
            if (!string.IsNullOrEmpty(status)) lista = lista.Where(c => c.Status == status).ToList();
            lista = lista.OrderByDescending(c => c.Status == "aberto").ThenBy(c => c.AbertoEm).ToList();

            ViewBag.AndarFiltro = andar;
            ViewBag.StatusFiltro = status;
            return View(lista);
        }

        private static List<ChamadoItem> MockSuporte()
        {
            var t = DateTime.Now;
            return new List<ChamadoItem>
            {
                new ChamadoItem { Id = 0, Codigo = "CHM-210", SolicitanteNome = "Prof. Nunes", SalaNumero = 201, AndarNumero = 2, Titulo = "Hard-drive replacement", Categoria = "Other", Prioridade = "alta", Status = "em_atendimento", MonitorNome = "IT support", EncaminhadoSuporte = true, AbertoEm = t.AddMinutes(-22) },
                new ChamadoItem { Id = 0, Codigo = "CHM-330", SolicitanteNome = "Marina Reis", SalaNumero = 308, AndarNumero = 3, Titulo = "Room network outage", Categoria = "No internet access", Prioridade = "alta", Status = "aberto", EncaminhadoSuporte = true, AbertoEm = t.AddMinutes(-9) },
                new ChamadoItem { Id = 0, Codigo = "CHM-415", SolicitanteNome = "Prof. Castro", SalaNumero = 405, AndarNumero = 4, Titulo = "TV has no picture", Categoria = "Projector / TV", Prioridade = "media", Status = "aberto", EncaminhadoSuporte = true, AbertoEm = t.AddMinutes(-30) },
                new ChamadoItem { Id = 0, Codigo = "CHM-118", SolicitanteNome = "Lucas Pinto", SalaNumero = 108, AndarNumero = 1, Titulo = "Computer power-supply failure", Categoria = "Other", Prioridade = "media", Status = "resolvido", MonitorNome = "IT support", EncaminhadoSuporte = true, AbertoEm = t.AddMinutes(-90) },
            };
        }
    }
}
