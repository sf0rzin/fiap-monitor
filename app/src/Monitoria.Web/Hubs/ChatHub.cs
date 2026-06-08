using Microsoft.AspNet.SignalR;

namespace Monitoria.Web.Hubs
{
    // Chat em tempo real do atendimento. O ENVIO é por REST (persiste + idempotência);
    // o SignalR só PROPAGA para o grupo do chamado (monitor + aluno).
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

        // Chamado pelos controllers após persistir a mensagem.
        public static void Propagar(long chamadoId, object mensagem)
        {
            GlobalHost.ConnectionManager.GetHubContext<ChatHub>()
                .Clients.Group(Grupo(chamadoId)).novaMensagem(mensagem);
        }
    }
}
