using Amazon;
using Amazon.EC2;
using Amazon.EC2.Model;
using Amazon.SimpleSystemsManagement;
using Amazon.SimpleSystemsManagement.Model;
using Monitoria.ControlWorker;
using Monitoria.SalaControl;

// ============================================================================
// Agentless control worker for room 202.
//   Loop A: collect computer health through WinRM and submit signed reports.
//   Loop B: pull commands, shut down through WinRM, and start through the EC2 API.
// Nothing runs persistently on lab computers.
// ============================================================================

// Three Windows computers matching the room-202 seed and 10.3.ROOM.MACHINE scheme.
PcAlvo[] PCS =
{
    new() { Ip = "10.3.22.100", Hostname = "PROF-202",   Mac = "02:00:0a:03:16:64", Papel = "professor" },
    new() { Ip = "10.3.22.101", Hostname = "ALN-202-01", Mac = "02:00:0a:03:16:65", Papel = "aluno" },
    new() { Ip = "10.3.22.102", Hostname = "ALN-202-02", Mac = "02:00:0a:03:16:66", Papel = "aluno" }
};

string Env(string k, string def) => Environment.GetEnvironmentVariable(k) is { Length: > 0 } v ? v : def;
void Log(string m) => Console.WriteLine($"[{DateTime.UtcNow:HH:mm:ss}] {m}");

var baseUrl = Env("BASE_URL", "http://10.0.1.83");
var hcSecret = Env("HC_SECRET", "fiap-hc-dev-secret-replace-in-production");
var relaySecret = Env("RELAY_SECRET", "fiap-relay-dev-secret");
var relayId = Env("RELAY_ID", "00000000-0000-0000-0000-0000000000bb"); // control-202
var region = Env("AWS_REGION", "sa-east-1");
var pwParam = Env("PCPW_PARAM", "/monitoria-fiap/winpc-admin-pw");
var cmdLoopOn = Env("CMD_LOOP", "0") == "1"; // Enable only after the back end scopes the queue.
var pollHealth = int.Parse(Env("POLL_SAUDE_S", "30"));
var pollCmd = int.Parse(Env("POLL_CMD_S", "5"));
var theftFlag = Env("THEFT_FLAG", @"C:\monitoria-control\theft.flag");

// Theft simulation: each "ip|identifier" line omits that component from the report,
// matching the payload produced when WinRM observes missing hardware. The back-end
// inventory comparison and alert remain real.
void ApplyTheftSimulation(SaudePc s)
{
    if (!s.Online || s.Componentes == null || s.Componentes.Length == 0) return;
    if (!File.Exists(theftFlag)) return;
    var drop = new HashSet<string>();
    foreach (var l in File.ReadAllLines(theftFlag))
    { var t = l.Trim(); if (t.Contains("|")) drop.Add(t); }
    if (drop.Count == 0) return;
    s.Componentes = s.Componentes.Where(c => !drop.Contains(s.Ip + "|" + c.Identificador)).ToArray();
}

// Read the lab administrator password from the only SSM parameter allowed to this role.
Log($"reading the computer password from SSM parameter {pwParam}...");
string pcpw;
using (var ssm = new AmazonSimpleSystemsManagementClient(RegionEndpoint.GetBySystemName(region)))
{
    var resp = await ssm.GetParameterAsync(new GetParameterRequest { Name = pwParam, WithDecryption = true });
    pcpw = resp.Parameter.Value;
}
Environment.SetEnvironmentVariable("PCPW", pcpw); // Inherited by child PowerShell processes.

var http = new HttpClient { Timeout = TimeSpan.FromSeconds(30) };
var back = new BackClient(http, baseUrl, hcSecret, relaySecret, relayId);
var winrm = new WinRm();
var ec2 = new AmazonEC2Client(RegionEndpoint.GetBySystemName(region));
var managedIps = new HashSet<string>(PCS.Select(p => p.Ip));

Log($"worker started. back={baseUrl} computers={PCS.Length} commandLoop={cmdLoopOn}");

// ---------------- Loop A: agentless health ----------------
async Task HealthLoop()
{
    while (true)
    {
        foreach (var pc in PCS)
        {
            try
            {
                var saude = await winrm.LerSaudeAsync(pc);
                ApplyTheftSimulation(saude);
                var r = await back.ReportarSaudeAsync(saude);
                Log($"health {pc.Ip} online={saude.Online} cpu={saude.CpuPct} mem={saude.MemPct} -> {r}");
            }
            catch (Exception e) { Log($"health {pc.Ip} ERROR {e.Message}"); }
        }
        await Task.Delay(TimeSpan.FromSeconds(pollHealth));
    }
}

// ---------------- Loop B: power commands ----------------
async Task<string> LigarAsync(string ip, bool reboot)
{
    var d = await ec2.DescribeInstancesAsync(new DescribeInstancesRequest
    {
        Filters = new() { new Filter("private-ip-address", new() { ip }) }
    });
    var inst = d.Reservations.SelectMany(r => r.Instances).FirstOrDefault()
               ?? throw new Exception($"No instance found for {ip}");
    var id = inst.InstanceId;

    if (reboot && inst.State.Name == InstanceStateName.Running)
        await ec2.StopInstancesAsync(new StopInstancesRequest { InstanceIds = new() { id } });

    await ec2.StartInstancesAsync(new StartInstancesRequest { InstanceIds = new() { id } });
    return id;
}

async Task CommandLoop()
{
    while (true)
    {
        try
        {
            var queue = await back.PuxarFilaAsync();
            foreach (var c in queue)
            {
                if (!managedIps.Contains(c.Ip)) continue; // The command belongs to another room.
                Log($"command '{c.Tipo}' for {c.Ip} (id={c.Id})");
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
                    Log($"command {c.Id} FAILED: {e.Message}");
                    await back.AckAsync(c.Id, "falhou", new { erro = e.Message, ip = c.Ip });
                }
            }
        }
        catch (Exception e) { Log($"queue ERROR {e.Message}"); }
        await Task.Delay(TimeSpan.FromSeconds(pollCmd));
    }
}

var tasks = new List<Task> { HealthLoop() };
if (cmdLoopOn) tasks.Add(CommandLoop());
await Task.WhenAll(tasks);
