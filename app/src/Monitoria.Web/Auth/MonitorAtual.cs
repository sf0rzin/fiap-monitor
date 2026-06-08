namespace Monitoria.Web.Auth
{
    // STUB de autenticação para a demo. Em produção, vem da sessão Entra (mesmo contrato).
    public static class MonitorAtual
    {
        public static System.Guid Id { get { return System.Guid.Parse("00000000-0000-0000-0000-000000000001"); } }
        public static int Andar { get { return 2; } }
        public static string Nome { get { return "Monitor do 2º Andar"; } }
        public static string Papel { get { return "monitor"; } }
        public static bool Coordenador { get { return false; } }
    }
}
