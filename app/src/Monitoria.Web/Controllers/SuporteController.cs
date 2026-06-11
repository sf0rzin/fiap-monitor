using System;
using System.Collections.Generic;
using System.Linq;
using System.Web.Mvc;
using Monitoria.Web.Data;
using Monitoria.Web.Models;

namespace Monitoria.Web.Controllers
{
    // Fila do Suporte: chamados encaminhados de TODOS os andares, com filtros.
    public class SuporteController : Controller
    {
        public ActionResult Index(int? andar, string status)
        {
            var lista = new List<ChamadoItem>();
            lista.AddRange(ChamadoRepo.FilaSuporte()); // reais encaminhados
            lista.AddRange(MockSuporte());             // mock de outros andares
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
                new ChamadoItem { Id = 0, Codigo = "CHM-210", SolicitanteNome = "Prof. Nunes",  SalaNumero = 201, AndarNumero = 2, Titulo = "Troca de HD (hardware)",    Categoria = "Outro",                  Prioridade = "alta",  Status = "em_atendimento", MonitorNome = "Suporte", EncaminhadoSuporte = true, AbertoEm = t.AddMinutes(-22) },
                new ChamadoItem { Id = 0, Codigo = "CHM-330", SolicitanteNome = "Marina Reis",   SalaNumero = 308, AndarNumero = 3, Titulo = "Rede caiu na sala toda",    Categoria = "Sem acesso à internet",  Prioridade = "alta",  Status = "aberto",          EncaminhadoSuporte = true, AbertoEm = t.AddMinutes(-9) },
                new ChamadoItem { Id = 0, Codigo = "CHM-415", SolicitanteNome = "Prof. Castro",  SalaNumero = 405, AndarNumero = 4, Titulo = "TV não dá imagem",         Categoria = "Projetor / TV",          Prioridade = "media", Status = "aberto",          EncaminhadoSuporte = true, AbertoEm = t.AddMinutes(-30) },
                new ChamadoItem { Id = 0, Codigo = "CHM-118", SolicitanteNome = "Lucas Pinto",   SalaNumero = 108, AndarNumero = 1, Titulo = "Defeito na fonte do PC",   Categoria = "Outro",                  Prioridade = "media", Status = "resolvido",       MonitorNome = "Suporte", EncaminhadoSuporte = true, AbertoEm = t.AddMinutes(-90) },
            };
        }
    }
}
