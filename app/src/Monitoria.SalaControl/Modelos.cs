namespace Monitoria.SalaControl
{
    // Contrato compartilhado entre o intranet (net48) e o worker (net8). POCOs puros,
    // sem atributos de serialização (o worker mapeia os nomes JSON via naming policy).

    /// <summary>Um PC-alvo da sala (config estática: identidade na rede).</summary>
    public sealed class PcAlvo
    {
        public string Ip { get; set; }
        public string Hostname { get; set; }
        public string Mac { get; set; }
        public string Papel { get; set; } // professor | aluno
    }

    /// <summary>Componente de inventário (alvo da detecção de furto).</summary>
    public sealed class Componente
    {
        public string Tipo { get; set; }
        public string Identificador { get; set; }
    }

    /// <summary>
    /// Payload de saúde. Os nomes JSON (ip, cpu_pct, ...) saem do snake_case das
    /// propriedades via JsonNamingPolicy no worker — batendo com o HealthController.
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

    /// <summary>Comando puxado da fila do back (/Relay/Fila).</summary>
    public sealed class ComandoRelay
    {
        public long Id { get; set; }
        public string Tipo { get; set; } // wol | shutdown | reboot
        public string Ip { get; set; }
        public string Mac { get; set; }
    }
}
