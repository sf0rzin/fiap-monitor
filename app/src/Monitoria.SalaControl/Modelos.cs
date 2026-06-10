using System.Text.Json.Serialization;

namespace Monitoria.SalaControl
{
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
        [JsonPropertyName("tipo")] public string Tipo { get; set; }
        [JsonPropertyName("identificador")] public string Identificador { get; set; }
    }

    /// <summary>
    /// Payload de saúde — formato IDÊNTICO ao que o HealthController espera.
    /// Os nomes JSON são minúsculos de propósito (contrato com o back).
    /// </summary>
    public sealed class SaudePc
    {
        [JsonPropertyName("hostname")] public string Hostname { get; set; }
        [JsonPropertyName("ip")] public string Ip { get; set; }
        [JsonPropertyName("mac")] public string Mac { get; set; }
        [JsonPropertyName("ts")] public string Ts { get; set; }
        [JsonPropertyName("nonce")] public string Nonce { get; set; }
        [JsonPropertyName("online")] public bool Online { get; set; }
        [JsonPropertyName("cpu_pct")] public double? CpuPct { get; set; }
        [JsonPropertyName("mem_pct")] public double? MemPct { get; set; }
        [JsonPropertyName("disco_livre_gb")] public double? DiscoLivreGb { get; set; }
        [JsonPropertyName("temp_cpu_c")] public double? TempCpuC { get; set; }
        [JsonPropertyName("uptime_seg")] public long? UptimeSeg { get; set; }
        [JsonPropertyName("usuario_logado")] public string UsuarioLogado { get; set; }
        [JsonPropertyName("componentes")] public Componente[] Componentes { get; set; }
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
