using System.Web.Mvc;
using Monitoria.Web.Auth;
using Monitoria.Web.Data;

namespace Monitoria.Web.Controllers
{
    public class SalasController : Controller
    {
        // Lista as salas do andar do monitor logado (roteamento por andar).
        public ActionResult Index()
        {
            var salas = SalasRepo.SalasDoAndar(MonitorAtual.Andar);
            ViewBag.Andar = MonitorAtual.Andar;
            ViewBag.Monitor = MonitorAtual.Nome;
            return View(salas);
        }

        // Dashboard de uma sala (máquinas + health). RBAC por andar.
        public ActionResult Detalhe(int id)
        {
            var d = SalasRepo.Detalhe(id);
            if (d == null) return HttpNotFound();

            if (!MonitorAtual.Coordenador && d.Sala.AndarNumero != MonitorAtual.Andar)
                return new HttpStatusCodeResult(403, "Sala fora do seu andar");

            return View(d);
        }
    }
}
