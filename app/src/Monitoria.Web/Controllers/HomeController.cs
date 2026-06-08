using System.Web.Mvc;

namespace Monitoria.Web.Controllers
{
    public class HomeController : Controller
    {
        // Landing do Painel da Monitoria (placeholder até o login/stub e os módulos).
        public ActionResult Index()
        {
            return View();
        }
    }
}
