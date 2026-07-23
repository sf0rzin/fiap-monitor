using Microsoft.Owin;
using Owin;

[assembly: OwinStartup(typeof(Monitoria.Web.Startup))]

namespace Monitoria.Web
{
    public class Startup
    {
        public void Configuration(IAppBuilder app)
        {
            app.MapSignalR(); // Exposes /signalr for chat hubs.
        }
    }
}
