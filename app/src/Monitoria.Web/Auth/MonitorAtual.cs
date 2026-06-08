namespace Monitoria.Web.Auth
{
    // STUB de autenticação para a demo. Em produção, vem da sessão Entra (mesmo contrato).
    public static class MonitorAtual
    {
        public static int Andar { get { return 2; } }
        public static string Nome { get { return "Monitor do 2º Andar"; } }
        public static string Papel { get { return "monitor"; } }
        public static bool Coordenador { get { return false; } }
    }
}
