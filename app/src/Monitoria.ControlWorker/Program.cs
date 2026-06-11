using Amazon;
using Amazon.EC2;
using Amazon.EC2.Model;
using Amazon.SimpleSystemsManagement;
using Amazon.SimpleSystemsManagement.Model;
using Monitoria.ControlWorker;
using Monitoria.SalaControl;

// ============================================================================
// Servidor de controle — worker AGENTLESS da sala 202.
//   Loop A (saúde): WinRM lê cada PC e reporta a /Health/Report (assinado).
//   Loop B (comandos): puxa /Relay/Fila, desliga via WinRM, liga via EC2 power API.
// Nada roda nos PCs da sala.
// ============================================================================

// --- Os 3 PCs Windows reais da sala 202 (espelham o seed e o 10.3.SALA.MAQUINA) ---
PcAlvo[] PCS =
{
    new() { Ip = "10.3.22.100", Hostname = "PROF-202",   Mac = "02:00:0a:03:16:64", Papel = "professor" },
    new() { Ip = "10.3.22.101", Hostname = "ALN-202-01", Mac = "02:00:0a:03:16:65", Papel = "aluno" },
    new() { Ip = "10.3.22.102", Hostname = "ALN-202-02", Mac = "02:00:0a:03:16:66", Papel = "aluno" }
};

string Env(string k, string def) => Environment.GetEnvironmentVariable(k) is { Length: > 0 } v ? v : def;
void Log(string m) => Console.WriteLine($"[{DateTime.UtcNow:HH:mm:ss}] {m}");

var baseUrl = Env("BASE_URL", "http://10.0.1.83");
var hcSecret = Env("HC_SECRET", "fiap-hc-dev-secret-troque-em-prod");
var relaySecret = Env("RELAY_SECRET", "fiap-relay-dev-secret");
var relayId = Env("RELAY_ID", "00000000-0000-0000-0000-0000000000bb"); // control-202
var region = Env("AWS_REGION", "sa-east-1");
var pwParam = Env("PCPW_PARAM", "/monitoria-fiap/winpc-admin-pw");
var cmdLoopOn = Env("CMD_LOOP", "0") == "1"; // ligar só depois do back com Fila escopada
var pollSaude = int.Parse(Env("POLL_SAUDE_S", "30"));
var pollCmd = int.Parse(Env("POLL_CMD_S", "5"));
var furtoFlag = Env("FURTO_FLAG", @"C:\monitoria-control\furto.flag");

// Simulação de furto: se o flag listar "ip|identificador", o worker OMITE esse componente
// do reporte — exatamente como se o WinRM lesse um PC com o pente faltando. A DETECÇÃO
// (diff + alerta) no back é 100% real. (Mesma ideia do /tmp/furto.flag do demo da 201.)
void AplicarFurto(SaudePc s)
{
    if (!s.Online || s.Componentes == null || s.Componentes.Length == 0) return;
    if (!File.Exists(furtoFlag)) return;
    var drop = new HashSet<string>();
    foreach (var l in File.ReadAllLines(furtoFlag))
    { var t = l.Trim(); if (t.Contains("|")) drop.Add(t); }
    if (drop.Count == 0) return;
    s.Componentes = s.Componentes.Where(c => !drop.Contains(s.Ip + "|" + c.Identificador)).ToArray();
}

// Senha de admin dos PCs: lida do SSM (a role do nó só consegue ESTE parâmetro).
Log($"lendo senha do SSM {pwParam}...");
string pcpw;
using (var ssm = new AmazonSimpleSystemsManagementClient(RegionEndpoint.GetBySystemName(region)))
{
    var resp = await ssm.GetParameterAsync(new GetParameterRequest { Name = pwParam, WithDecryption = true });
    pcpw = resp.Parameter.Value;
}
Environment.SetEnvironmentVariable("PCPW", pcpw); // herdada pelos powershell.exe filhos

var http = new HttpClient { Timeout = TimeSpan.FromSeconds(30) };
var back = new BackClient(http, baseUrl, hcSecret, relaySecret, relayId);
var winrm = new WinRm();
var ec2 = new AmazonEC2Client(RegionEndpoint.GetBySystemName(region));
var ipsNossos = new HashSet<string>(PCS.Select(p => p.Ip));

Log($"worker iniciado. back={baseUrl} pcs={PCS.Length} cmdLoop={cmdLoopOn}");

// ---------------- Loop A: saúde (agentless) ----------------
async Task LoopSaude()
{
    while (true)
    {
        foreach (var pc in PCS)
        {
            try
            {
                var saude = await winrm.LerSaudeAsync(pc);
                AplicarFurto(saude);
                var r = await back.ReportarSaudeAsync(saude);
                Log($"health {pc.Ip} online={saude.Online} cpu={saude.CpuPct} mem={saude.MemPct} -> {r}");
            }
            catch (Exception e) { Log($"health {pc.Ip} ERRO {e.Message}"); }
        }
        await Task.Delay(TimeSpan.FromSeconds(pollSaude));
    }
}

// ---------------- Loop B: comandos (desligar/ligar) ----------------
async Task<string> LigarAsync(string ip, bool reboot)
{
    var d = await ec2.DescribeInstancesAsync(new DescribeInstancesRequest
    {
        Filters = new() { new Filter("private-ip-address", new() { ip }) }
    });
    var inst = d.Reservations.SelectMany(r => r.Instances).FirstOrDefault()
               ?? throw new Exception($"instância não encontrada p/ {ip}");
    var id = inst.InstanceId;

    if (reboot && inst.State.Name == InstanceStateName.Running)
        await ec2.StopInstancesAsync(new StopInstancesRequest { InstanceIds = new() { id } });

    await ec2.StartInstancesAsync(new StartInstancesRequest { InstanceIds = new() { id } });
    return id;
}

async Task LoopComandos()
{
    while (true)
    {
        try
        {
            var fila = await back.PuxarFilaAsync();
            foreach (var c in fila)
            {
                if (!ipsNossos.Contains(c.Ip)) continue; // não é da sala 202
                Log($"comando '{c.Tipo}' em {c.Ip} (id={c.Id})");
                try
                {
                    if (c.Tipo == "shutdown")
                    {
                        await winrm.DesligarAsync(c.Ip);
                        await back.AckAsync(c.Id, "executado", new { via = "winrm-shutdown", ip = c.Ip });
                    }
                    else if (c.Tipo is "wol" or "reboot")
                    {
                        var id = await LigarAsync(c.Ip, c.Tipo == "reboot");
                        await back.AckAsync(c.Id, "executado", new { via = "ec2-start", instancia = id, ip = c.Ip });
                    }
                }
                catch (Exception e)
                {
                    Log($"comando {c.Id} FALHOU: {e.Message}");
                    await back.AckAsync(c.Id, "falhou", new { erro = e.Message, ip = c.Ip });
                }
            }
        }
        catch (Exception e) { Log($"fila ERRO {e.Message}"); }
        await Task.Delay(TimeSpan.FromSeconds(pollCmd));
    }
}

var tarefas = new List<Task> { LoopSaude() };
if (cmdLoopOn) tarefas.Add(LoopComandos());
await Task.WhenAll(tarefas);
