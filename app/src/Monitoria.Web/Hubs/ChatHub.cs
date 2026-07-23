using Microsoft.AspNet.SignalR;

namespace Monitoria.Web.Hubs
{
    // REST persists chat messages and enforces idempotency; SignalR only broadcasts
    // committed messages to the request group.
    public class ChatHub : Hub
    {
        public void Entrar(long chamadoId)
        {
            Groups.Add(Context.ConnectionId, Grupo(chamadoId));
        }

        public static string Grupo(long chamadoId)
        {
            return "chamado-" + chamadoId;
        }

        // Controllers call this method only after persistence succeeds.
        public static void Propagar(long chamadoId, object mensagem)
        {
            GlobalHost.ConnectionManager.GetHubContext<ChatHub>()
                .Clients.Group(Grupo(chamadoId)).novaMensagem(mensagem);
        }

        // Notify both participants that the support session has closed.
        public static void Encerrar(long chamadoId)
        {
            GlobalHost.ConnectionManager.GetHubContext<ChatHub>()
                .Clients.Group(Grupo(chamadoId)).chamadoEncerrado();
        }
    }
}
