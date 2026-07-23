namespace Monitoria.Web.Auth
{
    // Authentication stub for the demo. Production should use the Entra ID session.
    public static class MonitorAtual
    {
        public static System.Guid Id { get { return System.Guid.Parse("00000000-0000-0000-0000-000000000001"); } }
        public static int Andar { get { return 2; } }
        public static string Nome { get { return "Floor 2 monitor"; } }
        public static string Papel { get { return "monitor"; } }
        public static bool Coordenador { get { return false; } }
    }
}
