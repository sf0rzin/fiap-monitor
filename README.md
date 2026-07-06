# Monitoring Panel

Student support and **agentless** room control, embedded in the FIAP intranet.

## Overview

Two modules embedded in the **intranet itself** (ASP.NET MVC 5), with the same stack, the same login and the same visual identity.

| | M1 — Student Support | M2 — Rooms and Equipment |
|---|---|---|
| **Problem** | Tickets in a shared Teams chat; the monitor goes to the room and interrupts the class | Manual room-by-room power on/off; invisible faults; component theft |
| **Solution** | Per-floor routed queue + real-time chat (SignalR); remote resolution | Health, power on/off and theft detection **with nothing installed on the PCs** |

## Architecture

The rooms are an **isolated network**: neither the monitor nor the internet can reach them. Only the **control server** has a path to them. Between the server and the back, communication is **pull** (the back never initiates a connection inward); between the server and the PCs, it's a direct WinRM call.

```mermaid
flowchart LR
    Monitor["Monitor<br/>(browser)"] -->|HTTPS| Intranet["Intranet + Panel<br/>ASP.NET MVC 5"]
    Intranet <--> DB[("SQL Server<br/>queue + state")]
    Control["Control server<br/>worker .NET 8"] -. "pulls the queue<br/>GET /Relay/Fila" .-> Intranet
    Control -->|"POST /Health/Report<br/>POST /Relay/Ack"| Intranet
    Control ==>|WinRM| Prof
    Control ==>|WinRM| Aluno1
    Control ==>|WinRM| Aluno2
    subgraph Sala["Isolated room — 10.3.SALA.x (no internet)"]
        Prof["Teacher PC .100<br/>(always on)"]
        Aluno1["Student PC .101"]
        Aluno2["Student PC .102"]
    end
```

**Principles**

- **Pull between back and server** — the back enqueues; the control server pulls the queue, executes and confirms. The back/monitor exposes no inbound port to the isolated network.
- **Agentless** — nothing installed on the endpoints; the control uses **native WinRM** (the same one a GPO enables across the fleet), invisible to the user.
- **Least-privilege** — the control server can only power the room machines on/off; it doesn't touch the rest of the infra.
- **Integrity** — every health report is signed with HMAC-SHA256 over the raw body; every action is audited (append-only).
- **Shared SDK** — the `Monitoria.SalaControl` library (.NET Standard 2.0, zero dependencies) is referenced by the intranet (net48) **and** by the worker (net8): the same contract on both.

### Lifecycle of a command (power on/off)

```mermaid
sequenceDiagram
    participant M as Monitor
    participant B as Intranet (back)
    participant C as Control server
    participant PC as Room PC
    M->>B: Power on / Power off
    B->>B: enqueues the command
    C->>B: GET /Relay/Fila (pull, scoped by relay)
    B-->>C: pending command
    alt power off
        C->>PC: WinRM — shutdown /s /f
    else power on
        C->>PC: Wake-on-LAN from the teacher's PC<br/>(in the demo: cloud power API)
    end
    C->>B: POST /Relay/Ack (state + audit)
```

### Health collection (agentless)

```mermaid
sequenceDiagram
    participant C as Control server
    participant PC as Room PC
    participant B as Intranet (back)
    loop periodic (configurable interval)
        C->>PC: WinRM — Get-CimInstance (CPU/RAM/disk/inventory)
        PC-->>C: metrics
        C->>B: POST /Health/Report (HMAC-SHA256 signed)
        B->>B: validates signature + IP · inventory diff (theft)
    end
```

Full details (domain, API, security, infra) in [`docs/ARQUITETURA.md`](docs/ARQUITETURA.md).

## Integrate into the intranet

Adoption in an existing ASP.NET system is small: reference the SDK, expose the endpoints and point the control server at the back.

**1. Reference the shared SDK** (one line in the `.csproj`):

```xml
<ProjectReference Include="..\Monitoria.SalaControl\Monitoria.SalaControl.csproj" />
```

**2. Enqueue a command** (in the intranet controller) — it's one line:

```csharp
[HttpPost]
public ActionResult Desligar(int sala, int pc)
{
    ComandoRepo.EnfileirarParaMaquina(sala, pc, "shutdown", monitorId);
    return RedirectToAction("Detalhe", new { id = sala });
}
```

**3. Read a PC's health without installing anything on it** (on the control server):

```csharp
var saude = await winrm.LerSaudeAsync(pc);   // WinRM Get-CimInstance
await back.ReportarSaudeAsync(saude);        // POST /Health/Report (HMAC signed)
```

What actually runs against each PC is a native WinRM call — **no window, invisible to the logged-in user, nothing installed**:

```powershell
Invoke-Command -ComputerName $ip -Credential $cred -ScriptBlock {
    Get-CimInstance Win32_OperatingSystem
}
```

## Stack

- **App:** ASP.NET MVC 5 + Razor (.NET Framework 4.8), SignalR — mirrors the real intranet stack
- **Control server:** worker .NET 8 (native WinRM + AWS SDK)
- **Database:** SQL Server 2022
- **Infra:** AWS (`sa-east-1`), Terraform; deploy via SSM; CloudFront at the edge

## How to run (demo on AWS)

```bash
cd infra && terraform init && terraform apply      # provisions the infra
# deploy the app and the worker via SSM:
bash infra/deploy/redeploy-web.sh
bash infra/deploy/redeploy-worker.sh
```

## Production roadmap (speculative)

> We don't have the exact design of FIAP's infra — the below is a deployment **hypothesis**, not a confirmed plan. Each item needs to be validated with the IT team.

- **Authentication:** swap the stub for the **Entra/SSO session** the intranet already has (the auth cookies already exist).
- **WinRM:** confirm it's enabled by **GPO** across the fleet; create a **service account** (ideally a gMSA) with minimal permission; WinRM over **HTTPS/Kerberos** (not NTLM/workgroup as in the demo).
- **Control server:** bring it up as a **Windows VM on the existing virtualization host**; rules on the **perimeter firewall (FortiGate)** opening the path from the server to the labs.
- **Power on (real WoL):** the **teacher's PC** (always on, within the room's L2) emits the magic packet via WinRM; alternative: directed-broadcast on the switch.
- **Security:** anti-replay on health (nonce + time window). Per-floor access control is out of scope for the prototype (it could come from Entra groups, if desired).

## Structure

```
app/
  src/Monitoria.Web/            Intranet + Panel (MVC 5, SignalR)
  src/Monitoria.SalaControl/    Shared SDK (DTOs + HMAC), .NET Standard 2.0
  src/Monitoria.ControlWorker/  Control server (worker .NET 8, WinRM)
db/                             Migrations + seed (SQL Server and PostgreSQL)
infra/                          Terraform + deploy scripts (SSM)
docs/                           Architecture
```
