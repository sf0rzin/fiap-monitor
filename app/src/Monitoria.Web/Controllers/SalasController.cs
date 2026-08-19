using System.Web.Mvc;
using Monitoria.Web.Auth;
using Monitoria.Web.Data;

namespace Monitoria.Web.Controllers
{
    public class SalasController : Controller
    {
        // List rooms assigned to the signed-in monitor's floor.
        public ActionResult Index()
        {
            var salas = SalasRepo.SalasDoAndar(MonitorAtual.Andar);
            ViewBag.Andar = MonitorAtual.Andar;
            ViewBag.Monitor = MonitorAtual.Nome;
            return View(salas);
        }

        // Room computer and health dashboard with floor-based access control.
        public ActionResult Detalhe(int id)
        {
            var d = SalasRepo.Detalhe(id);
            if (d == null) return HttpNotFound();

            if (!MonitorAtual.Coordenador && d.Sala.AndarNumero != MonitorAtual.Andar)
                return new HttpStatusCodeResult(403, "This room is outside your assigned floor");

            return View(d);
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        public ActionResult Ligar(int id) { return Enfileirar(id, "wol", "Wake-on-LAN"); }

        [HttpPost]
        [ValidateAntiForgeryToken]
        public ActionResult Desligar(int id) { return Enfileirar(id, "shutdown", "Shutdown"); }

        // Per-computer control: id is the room number and pc is the computer number.
        [HttpPost]
        [ValidateAntiForgeryToken]
        public ActionResult LigarMaquina(int id, int pc) { return EnfileirarMaquina(id, pc, "wol", "Wake-on-LAN"); }

        [HttpPost]
        [ValidateAntiForgeryToken]
        public ActionResult DesligarMaquina(int id, int pc) { return EnfileirarMaquina(id, pc, "shutdown", "Shutdown"); }

        private ActionResult EnfileirarMaquina(int numeroSala, int pc, string tipo, string label)
        {
            var d = SalasRepo.Detalhe(numeroSala);
            if (d == null) return HttpNotFound();
            if (!MonitorAtual.Coordenador && d.Sala.AndarNumero != MonitorAtual.Andar)
                return new HttpStatusCodeResult(403, "This room is outside your assigned floor");

            ComandoRepo.EnfileirarParaMaquina(numeroSala, pc, tipo, MonitorAtual.Id);
            TempData["flash"] = label + " sent to computer ." + pc + ".";
            return RedirectToAction("Detalhe", new { id = numeroSala });
        }

        private ActionResult Enfileirar(int numeroSala, string tipo, string label)
        {
            var d = SalasRepo.Detalhe(numeroSala);
            if (d == null) return HttpNotFound();
            if (!MonitorAtual.Coordenador && d.Sala.AndarNumero != MonitorAtual.Andar)
                return new HttpStatusCodeResult(403, "This room is outside your assigned floor");

            ComandoRepo.EnfileirarParaSala(numeroSala, tipo, MonitorAtual.Id);
            TempData["flash"] = label + " sent to room " + numeroSala + ".";
            return RedirectToAction("Detalhe", new { id = numeroSala });
        }
    }
}
