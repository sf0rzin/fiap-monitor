using System.Web.Mvc;
using Monitoria.Web.Data;
using Monitoria.Web.Hubs;

namespace Monitoria.Web.Controllers
{
    // Lado do ALUNO/PROFESSOR (sem login): abre o chamado pelo QR e acompanha pelo chat.
    public class ChamadoController : Controller
    {
        // GET /Chamado/Novo?sala=201  (deep-link do QR na mesa do professor)
        public ActionResult Novo(int? sala)
        {
            ViewBag.Categorias = ChamadoRepo.Categorias();
            ViewBag.Sala = sala;
            return View();
        }

        // Mockup do QR na mesa do professor / tela de login: leva ao formulário de chamado.
        public ActionResult Mesa(int? sala)
        {
            ViewBag.Sala = sala ?? 201;
            return View();
        }

        [HttpPost]
        public ActionResult Criar(string nome, int sala, short? categoria, string titulo, string descricao)
        {
            if (string.IsNullOrWhiteSpace(nome) || string.IsNullOrWhiteSpace(titulo))
            {
                ViewBag.Categorias = ChamadoRepo.Categorias();
                ViewBag.Sala = sala;
                ViewBag.Erro = "Preencha seu nome e o problema.";
                return View("Novo");
            }
            var r = ChamadoRepo.Criar(nome.Trim(), sala, categoria, titulo.Trim(), descricao);
            return RedirectToAction("Acompanhar", new { codigo = r.Codigo });
        }

        // GET /Chamado/Acompanhar?codigo=CHM-...  (chat do aluno)
        public ActionResult Acompanhar(string codigo)
        {
            var d = ChamadoRepo.PorCodigo(codigo);
            if (d == null) return HttpNotFound();

            ViewBag.Papel = "aluno";
            ViewBag.AutorNome = d.Chamado.SolicitanteNome;
            ViewBag.SendUrl = Url.Action("Enviar");
            return View(d);
        }

        [HttpPost]
        public ActionResult Enviar(long id, string corpo, string nome)
        {
            if (string.IsNullOrWhiteSpace(corpo)) return new HttpStatusCodeResult(400);
            var autor = string.IsNullOrWhiteSpace(nome) ? "Aluno" : nome.Trim();
            var m = ChamadoRepo.AddMensagem(id, null, autor, "aluno", corpo.Trim());
            ChatHub.Propagar(id, new { autorNome = m.AutorNome, autorPapel = m.AutorPapel, corpo = m.Corpo, enviadaEm = m.EnviadaEm.ToString("HH:mm") });
            return Json(new { ok = true });
        }
    }
}
