# Architecture — FIAP Monitor

This document describes the prototype's domain, trust boundaries, control plane, and AWS topology. See the [project README](../README.md) for the product overview.

## 1. Core principle: isolation and pull-only control

Classrooms live on an isolated network (`10.3.ROOM.MACHINE`). Neither a monitor's browser nor the internet can route directly to them. Only the **control server** can reach lab computers, and communication is always initiated by that server.

A destructive action follows one audited path:

`monitor → intranet authorizes and queues → control server pulls and executes → lab`

The web application never opens a connection into a lab, and the control server exposes no inbound application port.

## 2. Domain model

The database identifiers retain their original Portuguese names because they are existing prototype contracts.

```mermaid
erDiagram
    ANDAR ||--o{ SALA : contains
    SALA ||--o{ MAQUINA : contains
    MAQUINA ||--|| HEALTH_SNAPSHOT_ATUAL : reports
    MAQUINA ||--o{ INVENTARIO_COMPONENTE : expects
    MAQUINA ||--o{ COMANDO_MAQUINA : receives
    SALA ||--o{ CHAMADO : originates
    CHAMADO ||--|| CONVERSA : owns
    SERVIDOR_RELAY ||--o{ RELAY_SALA : serves
    SALA ||--o{ RELAY_SALA : assigned
```

- `andar`, `sala`, and `maquina` model the physical campus structure.
- `health_snapshot_atual` stores the latest state; `health_snapshot` preserves history.
- `inventario_componente` defines the expected hardware baseline used for theft detection.
- `comando_maquina` is the audited command queue for power operations.
- `servidor_relay` and `relay_sala` scope control servers to rooms.
- `chamado`, `conversa`, and `categoria_problema` implement the student support flow.
- `auditoria` is an append-only decision and execution log.
- `allowlist_rede` defines networks allowed to submit health reports.

## 3. Relevant endpoints

| Method | Route | Authentication | Purpose |
|---|---|---|---|
| `POST` | `/Health/Report` | HMAC-SHA256 and IP allowlist | Store health and compare inventory |
| `GET` | `/Relay/Fila` | `X-Relay-Secret` and `X-Relay-Id` | Pull pending commands |
| `POST` | `/Relay/Ack` | `X-Relay-Secret` | Acknowledge execution and append an audit entry |
| `GET` | `/Salas`, `/Salas/Detalhe/{n}` | Session | Display room and machine state |
| `POST` | `/Salas/{Ligar,Desligar}/{n}` | Session | Queue a room-wide power command |
| `POST` | `/Salas/{Ligar,Desligar}Maquina/{n}?pc=` | Session | Queue a machine power command |
| `*` | `/Atendimento`, `/Chamado/*`, `ChatHub` | Session | Support queue and real-time chat |

## 4. Agentless control plane

The Windows control worker runs two loops:

- **Health:** native WinRM invokes `Get-CimInstance` for CPU, memory, disk, uptime, and inventory. The worker signs the raw report with HMAC-SHA256 and submits it to `/Health/Report`.
- **Commands:** the worker pulls `/Relay/Fila`, executes shutdown through WinRM or power-on through the demo energy API, and acknowledges the result through `/Relay/Ack`.

Windows is the control host because it provides the native and reliable WinRM client for a Windows and Active Directory fleet. The worker should run under a dedicated least-privilege service account, never `SYSTEM`.

`Monitoria.SalaControl` targets .NET Standard 2.0 and has no external dependencies. Both the .NET Framework 4.8 intranet and the .NET 8 worker use it as their shared contract.

## 5. Security model

- HMAC-SHA256 protects report integrity over the raw request body.
- Security groups ensure only the control server can reach lab computers.
- The demo IAM role can start or stop only resources tagged as controllable.
- Every command decision and execution is appended to the audit log.
- Nonces and timestamps are produced, but replay-window enforcement remains future work.

## 6. AWS topology

```mermaid
flowchart TB
    Internet -->|HTTPS| CF["CloudFront"]
    CF --> Web["Windows EC2 — IIS<br/>Intranet + FIAP Monitor"]
    Web <-->|1433| DB["Linux EC2 — SQL Server container"]
    Control["Windows EC2 — control worker"] -. pull .-> Web
    subgraph VPC["VPC 10.0.0.0/16 + lab block 10.3.0.0/16"]
        Web
        DB
        Control
        subgraph Lab["Isolated subnet 10.3.22.x — no internet route"]
            Teacher["Teacher PC .100"]
            Students["Student PCs .101 and .102"]
        end
    end
    Control ==>|WinRM| Lab
```

- Room subnets have no default internet route.
- The web host exposes the panel through CloudFront.
- The control server has no public inbound application access.
- SSM and pre-signed S3 URLs deliver deployment artifacts.
- The AWS demo uses the cloud power API because EC2 does not honor Wake-on-LAN magic packets.

## 7. Prototype boundaries

Production integration still requires validation of FIAP's authentication, group policies, firewall rules, service accounts, Wake-on-LAN support, and anti-replay policy. The repository documents a technically plausible integration, not a confirmed production plan.
