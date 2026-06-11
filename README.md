# Project Ampulex

**Painel da Monitoria — FIAP.** Atendimento ao aluno e controle **agentless** de salas, embutido no intranet.

> Repositório privado e confidencial — uso interno FIAP. Nenhum dado pessoal de aluno (PII) é versionado.

## Visão geral

Dois módulos embutidos no **próprio intranet** da FIAP (ASP.NET MVC 5), com a mesma stack, o mesmo login e a mesma identidade visual.

| | M1 — Atendimento ao Aluno | M2 — Salas e Equipamentos |
|---|---|---|
| **Problema** | Chamados num chat coletivo do Teams; o monitor vai à sala e interrompe a aula | Ligar/desligar manual sala a sala; defeitos invisíveis; furto de componentes |
| **Solução** | Fila roteada por andar + chat em tempo real (SignalR); resolução remota | Saúde, ligar/desligar e detecção de furto **sem nada instalado nos PCs** |

## Arquitetura

As salas são **rede isolada**: nem o monitor nem a internet as alcançam. Apenas o **servidor de controle** tem caminho até elas, e opera em **pull-only** — não expõe porta de entrada.

```mermaid
flowchart LR
    Monitor["Monitor<br/>(navegador)"] -->|HTTPS| Intranet["Intranet + Painel<br/>ASP.NET MVC 5"]
    Intranet <-->|SQL| DB[("PostgreSQL<br/>fila + estado")]
    Control["Servidor de controle<br/>worker .NET 8"] -. "pull: GET /Relay/Fila" .-> Intranet
    Control -->|"POST /Health/Report · /Relay/Ack"| Intranet
    subgraph Sala["Sala isolada — 10.3.SALA.x"]
        direction TB
        Prof["PC professor .100<br/>(sempre ligado)"]
        Aluno1["PC aluno .101"]
        Aluno2["PC aluno .102"]
    end
    Control ==>|"WinRM nativo<br/>Get-CimInstance · shutdown"| Sala
    classDef iso fill:#1b1f24,stroke:#ea0562,stroke-width:2px,color:#e6e6e6;
    class Sala iso;
```

**Princípios**

- **Pull-only** — o back enfileira; o servidor de controle puxa a fila, executa e confirma. Sem inbound exposto.
- **Agentless** — nada instalado nos endpoints; o controle usa **WinRM nativo** (o mesmo que uma GPO habilita no parque).
- **Least-privilege** — o servidor de controle só pode ligar/desligar as máquinas de sala; não toca o resto da infra.
- **Integridade** — todo health é assinado por HMAC-SHA256 sobre o corpo bruto; toda ação é auditada (append-only).
- **SDK compartilhado** — a biblioteca `Monitoria.SalaControl` (.NET Standard 2.0, zero dependências) é referenciada pelo intranet (net48) **e** pelo worker (net8): o mesmo contrato nos dois.

### Ciclo de um comando (ligar/desligar)

```mermaid
sequenceDiagram
    participant M as Monitor
    participant B as Intranet (back)
    participant C as Servidor de controle
    participant PC as PC da sala
    M->>B: Ligar / Desligar
    B->>B: autoriza (RBAC por andar) + enfileira
    C->>B: GET /Relay/Fila (pull, escopo por relay)
    B-->>C: comando pendente
    alt desligar
        C->>PC: WinRM — shutdown /s /f
    else ligar
        C->>PC: Wake-on-LAN via PC do professor<br/>(na nuvem: API de energia)
    end
    C->>B: POST /Relay/Ack (estado + auditoria)
```

### Coleta de saúde (agentless)

```mermaid
sequenceDiagram
    participant C as Servidor de controle
    participant PC as PC da sala
    participant B as Intranet (back)
    loop a cada 30s
        C->>PC: WinRM — Get-CimInstance (CPU/RAM/disco/inventário)
        PC-->>C: métricas
        C->>B: POST /Health/Report (assinado HMAC-SHA256)
        B->>B: valida assinatura + IP · diff de inventário (furto)
    end
```

Detalhamento (domínio, API, segurança, infra) em [`docs/ARQUITETURA.md`](docs/ARQUITETURA.md).

## Stack

- **App:** ASP.NET MVC 5 + Razor (.NET Framework 4.8), SignalR — espelha a stack real do intranet
- **Servidor de controle:** worker .NET 8 (WinRM nativo + AWS SDK)
- **Banco:** PostgreSQL 16
- **Infra:** AWS (`sa-east-1`), Terraform; deploy via SSM; CloudFront na borda

## Como rodar (demo na AWS)

```bash
cd infra && terraform init && terraform apply      # provisiona a infra
# deploy do app e do worker via SSM:
bash infra/deploy/redeploy-web.sh
bash infra/deploy/redeploy-worker.sh
```

## Estrutura

```
app/
  src/Monitoria.Web/            Intranet + Painel (MVC 5, SignalR)
  src/Monitoria.SalaControl/    SDK compartilhado (DTOs + HMAC), .NET Standard 2.0
  src/Monitoria.ControlWorker/  Servidor de controle (worker .NET 8, WinRM)
db/                             Migrations + seed (Postgres)
infra/                          Terraform + scripts de deploy (SSM)
docs/                           Arquitetura
```
