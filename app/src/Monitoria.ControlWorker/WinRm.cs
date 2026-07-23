using System.Diagnostics;
using System.Text.Json;
using Monitoria.SalaControl;

namespace Monitoria.ControlWorker
{
    /// <summary>
    /// WinRM bridge that invokes the control node's native powershell.exe client to
    /// collect health and shut down computers. The child process inherits the password
    /// through PCPW; the credential never appears on the command line.
    /// </summary>
    public sealed class WinRm
    {
        private readonly string _dir = AppContext.BaseDirectory;

        public async Task<SaudePc> LerSaudeAsync(PcAlvo pc)
        {
            var saude = new SaudePc
            {
                Hostname = pc.Hostname,
                Ip = pc.Ip,
                Mac = pc.Mac,
                Ts = DateTime.UtcNow.ToString("o"),
                Nonce = Guid.NewGuid().ToString(),
                Online = false
            };

            string json;
            try { json = await RodarSondaAsync("health-probe.ps1", pc.Ip); }
            catch { return saude; } // Unreachable computers are reported as offline.

            try
            {
                using var doc = JsonDocument.Parse(json);
                var r = doc.RootElement;
                saude.Online = r.TryGetProperty("online", out var on) && on.GetBoolean();
                if (!saude.Online && r.TryGetProperty("erro", out var err) && err.ValueKind == JsonValueKind.String)
                    Console.WriteLine($"[probe {pc.Ip}] OFFLINE: {err.GetString()}");
                if (saude.Online)
                {
                    saude.CpuPct = D(r, "cpu_pct");
                    saude.MemPct = D(r, "mem_pct");
                    saude.DiscoLivreGb = D(r, "disco_livre_gb");
                    saude.UptimeSeg = L(r, "uptime_seg");
                    saude.UsuarioLogado = S(r, "usuario_logado");
                    saude.Componentes = LerComponentes(r);
                }
            }
            catch { saude.Online = false; }

            return saude;
        }

        public Task<string> DesligarAsync(string ip) => RodarSondaAsync("shutdown-pc.ps1", ip);

        private async Task<string> RodarSondaAsync(string script, string ip)
        {
            var psi = new ProcessStartInfo
            {
                FileName = "powershell.exe",
                RedirectStandardOutput = true,
                RedirectStandardError = true,
                UseShellExecute = false,
                CreateNoWindow = true
            };
            psi.ArgumentList.Add("-NoProfile");
            psi.ArgumentList.Add("-NonInteractive");
            psi.ArgumentList.Add("-ExecutionPolicy");
            psi.ArgumentList.Add("Bypass");
            psi.ArgumentList.Add("-File");
            psi.ArgumentList.Add(Path.Combine(_dir, "ps", script));
            psi.ArgumentList.Add("-Ip");
            psi.ArgumentList.Add(ip);

            using var p = Process.Start(psi) ?? throw new Exception("Could not start powershell.exe");
            var saidaTask = p.StandardOutput.ReadToEndAsync();
            var erroTask = p.StandardError.ReadToEndAsync();
            if (!p.WaitForExit(60000)) { try { p.Kill(true); } catch { } throw new Exception("timeout WinRM"); }
            var saida = (await saidaTask).Trim();
            var erro = (await erroTask).Trim();
            if (saida.Length == 0 && erro.Length > 0) throw new Exception(erro);
            return saida;
        }

        private static Componente[] LerComponentes(JsonElement r)
        {
            if (!r.TryGetProperty("componentes", out var c)) return Array.Empty<Componente>();
            // ConvertTo-Json may collapse a one-item list into an object; normalize both forms.
            if (c.ValueKind == JsonValueKind.Object)
                return new[] { ParseComp(c) };
            if (c.ValueKind != JsonValueKind.Array) return Array.Empty<Componente>();
            var lista = new List<Componente>();
            foreach (var item in c.EnumerateArray()) lista.Add(ParseComp(item));
            return lista.ToArray();
        }

        private static Componente ParseComp(JsonElement e) => new Componente
        {
            Tipo = e.TryGetProperty("tipo", out var t) ? t.GetString() : null,
            Identificador = e.TryGetProperty("identificador", out var i) ? i.GetString() : null
        };

        private static double? D(JsonElement r, string k) =>
            r.TryGetProperty(k, out var v) && v.ValueKind == JsonValueKind.Number ? v.GetDouble() : (double?)null;
        private static long? L(JsonElement r, string k) =>
            r.TryGetProperty(k, out var v) && v.ValueKind == JsonValueKind.Number ? v.GetInt64() : (long?)null;
        private static string S(JsonElement r, string k) =>
            r.TryGetProperty(k, out var v) && v.ValueKind == JsonValueKind.String ? v.GetString() : null;
    }
}
