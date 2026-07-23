using System.Web.Mvc;

namespace Monitoria.Web.Controllers
{
    public class HomeController : Controller
    {
        // FIAP Monitor landing page.
        public ActionResult Index()
        {
            return View();
        }
    }
}
