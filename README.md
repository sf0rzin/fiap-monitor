<p align="center">
  <img src="./assets/fiap-monitor-banner.png" alt="FIAP Monitor" width="100%" />
</p>

<p align="center">
  Student support and intelligent computer lab operations, built into the intranet.
</p>

<p align="center">
  <strong>1st place at FIAP's Intern Hackathon.</strong>
</p>

## The project

**FIAP Monitor** brings two previously disconnected workflows into one product:

- **Student support:** room-aware requests, floor-based routing, and real-time chat with the monitoring team.
- **Lab operations:** computer health, inventory, and remote control without endpoint agents.

The result is a single operational view of who needs help, where the issue is, and what can be resolved remotely.

## The solution

| Problem | FIAP Monitor's response |
|---|---|
| Help requests scattered across chats | A queue organized by floor, room, and priority |
| Monitors interrupt classes to diagnose issues | Real-time chat with device context |
| Lab failures are discovered only during use | Periodic health and inventory checks |
| Power operations require room-by-room work | Audited remote commands executed by the control server |

## How it works

```mermaid
flowchart LR
    Student["Student"] -->|support request| Panel["Intranet + FIAP Monitor"]
    Monitor["Monitor"] -->|support and commands| Panel
    Panel <--> DB[("SQL Server")]
    Control["Control server"] -. "secure pull" .-> Panel
    Control ==>|WinRM| Lab["Isolated lab"]
```

Labs remain isolated. The panel only queues actions; the control server pulls commands, executes them through **WinRM**, and reports the result. The back end never initiates a connection into the lab network.

## Key decisions

- **Agentless:** nothing is installed on student computers.
- **Pull-only:** communication preserves lab network isolation.
- **Secure by design:** HMAC-SHA256 reports, least-privilege permissions, and an audit trail for every action.
- **Realistic adoption:** the prototype mirrors the intranet stack—ASP.NET MVC 5, .NET Framework 4.8, and SQL Server.
- **Shared contract:** a .NET Standard library connects the legacy application to the .NET 8 worker without duplicating rules.

## Stack

| Layer | Technology |
|---|---|
| Application | ASP.NET MVC 5, Razor, and SignalR |
| Control plane | .NET 8 worker and WinRM |
| Data | SQL Server 2022 |
| Infrastructure | AWS, Terraform, SSM, and CloudFront |

## Repository

```text
app/     web application, shared SDK, and control worker
db/      migrations and deterministic demo data
infra/   infrastructure as code and deployment scripts
docs/    architecture and technical decisions
```

## Run the AWS demo

```bash
cd infra
terraform init
terraform apply

bash deploy/redeploy-web.sh
bash deploy/redeploy-worker.sh
```

The demo requires AWS credentials and Windows build tooling for the legacy application. See [`infra/README.md`](infra/README.md) for operations and [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the complete design, endpoints, and prototype boundaries.

> This repository contains a hackathon prototype. Integration with FIAP authentication, networking, and internal policies requires validation with the infrastructure team.
