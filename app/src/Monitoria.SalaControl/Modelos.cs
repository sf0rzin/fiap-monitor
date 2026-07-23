namespace Monitoria.SalaControl
{
    // Shared contract between the net48 intranet and the net8 worker. These are plain
    // POCOs; the worker maps JSON names through its naming policy.

    /// <summary>A room computer target with static network identity.</summary>
    public sealed class PcAlvo
    {
        public string Ip { get; set; }
        public string Hostname { get; set; }
        public string Mac { get; set; }
        public string Papel { get; set; } // Existing contract values: professor | aluno
    }

    /// <summary>An inventory component used by theft detection.</summary>
    public sealed class Componente
    {
        public string Tipo { get; set; }
        public string Identificador { get; set; }
    }

    /// <summary>
    /// Computer health payload. The worker's JsonNamingPolicy maps properties to the
    /// snake_case names expected by HealthController.
    /// </summary>
    public sealed class SaudePc
    {
        public string Hostname { get; set; }
        public string Ip { get; set; }
        public string Mac { get; set; }
        public string Ts { get; set; }
        public string Nonce { get; set; }
        public bool Online { get; set; }
        public double? CpuPct { get; set; }
        public double? MemPct { get; set; }
        public double? DiscoLivreGb { get; set; }
        public double? TempCpuC { get; set; }
        public long? UptimeSeg { get; set; }
        public string UsuarioLogado { get; set; }
        public Componente[] Componentes { get; set; }
    }

    /// <summary>A command pulled from the back-end queue at /Relay/Fila.</summary>
    public sealed class ComandoRelay
    {
        public long Id { get; set; }
        public string Tipo { get; set; } // wol | shutdown | reboot
        public string Ip { get; set; }
        public string Mac { get; set; }
    }
}
