# Painel da Monitoria

Atendimento ao aluno e controle **agentless** de salas, embutido no intranet da FIAP.

## Visão geral

Dois módulos embutidos no **próprio intranet** (ASP.NET MVC 5), com a mesma stack, o mesmo login e a mesma identidade visual.

| | M1 — Atendimento ao Aluno | M2 — Salas e Equipamentos |
|---|---|---|
| **Problema** | Chamados num chat coletivo do Teams; o monitor vai à sala e interrompe a aula | Ligar/desligar manual sala a sala; defeitos invisíveis; furto de componentes |
| **Solução** | Fila roteada por andar + chat em tempo real (SignalR); resolução remota | Saúde, ligar/desligar e detecção de furto **sem nada instalado nos PCs** |

## Arquitetura

As salas são **rede isolada**: nem o monitor nem a internet as alcançam. Apenas o **servidor de controle** tem caminho até elas. Entre o servidor e o back, a comunicação é **pull** (o back nunca inicia conexão para dentro); entre o servidor e os PCs, é uma chamada WinRM direta.

```mermaid
flowchart LR
    Monitor["Monitor<br/>(navegador)"] -->|HTTPS| Intranet["Intranet + Painel<br/>ASP.NET MVC 5"]
    Intranet <--> DB[("PostgreSQL<br/>fila + estado")]
    Control["Servidor de controle<br/>worker .NET 8"] -. "puxa a fila<br/>GET /Relay/Fila" .-> Intranet
    Control -->|"POST /Health/Report<br/>POST /Relay/Ack"| Intranet
    Control ==>|WinRM| Prof
    Control ==>|WinRM| Aluno1
    Control ==>|WinRM| Aluno2
    subgraph Sala["Sala isolada — 10.3.SALA.x (sem internet)"]
        Prof["PC professor .100<br/>(sempre ligado)"]
        Aluno1["PC aluno .101"]
        Aluno2["PC aluno .102"]
    end
```

**Princípios**

- **Pull entre back e servidor** — o back enfileira; o servidor de controle puxa a fila, executa e confirma. O back/monitor não expõe porta de entrada para a rede isolada.
- **Agentless** — nada instalado nos endpoints; o controle usa **WinRM nativo** (o mesmo que uma GPO habilita no parque), invisível para o usuário.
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
    B->>B: enfileira o comando
    C->>B: GET /Relay/Fila (pull, escopo por relay)
    B-->>C: comando pendente
    alt desligar
        C->>PC: WinRM — shutdown /s /f
    else ligar
        C->>PC: Wake-on-LAN pelo PC do professor<br/>(na demo: API de energia da nuvem)
    end
    C->>B: POST /Relay/Ack (estado + auditoria)
```

### Coleta de saúde (agentless)

```mermaid
sequenceDiagram
    participant C as Servidor de controle
    participant PC as PC da sala
    participant B as Intranet (back)
    loop periódico (intervalo configurável)
        C->>PC: WinRM — Get-CimInstance (CPU/RAM/disco/inventário)
        PC-->>C: métricas
        C->>B: POST /Health/Report (assinado HMAC-SHA256)
        B->>B: valida assinatura + IP · diff de inventário (furto)
    end
```

Detalhamento (domínio, API, segurança, infra) em [`docs/ARQUITETURA.md`](docs/ARQUITETURA.md).

## Integrar no intranet

A adoção num sistema ASP.NET existente é pequena: referenciar o SDK, expor os endpoints e apontar o servidor de controle para o back.

**1. Referenciar o SDK compartilhado** (uma linha no `.csproj`):

```xml
<ProjectReference Include="..\Monitoria.SalaControl\Monitoria.SalaControl.csproj" />
```

**2. Enfileirar um comando** (no controller do intranet) — é uma linha:

```csharp
[HttpPost]
public ActionResult Desligar(int sala, int pc)
{
    ComandoRepo.EnfileirarParaMaquina(sala, pc, "shutdown", monitorId);
    return RedirectToAction("Detalhe", new { id = sala });
}
```

**3. Ler a saúde de um PC sem instalar nada nele** (no servidor de controle):

```csharp
var saude = await winrm.LerSaudeAsync(pc);   // WinRM Get-CimInstance
await back.ReportarSaudeAsync(saude);        // POST /Health/Report (assinado HMAC)
```

O que de fato roda contra cada PC é uma chamada WinRM nativa — **sem janela, invisível para o usuário logado, nada instalado**:

```powershell
Invoke-Command -ComputerName $ip -Credential $cred -ScriptBlock {
    Get-CimInstance Win32_OperatingSystem
}
```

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

## Roadmap de produção (especulativo)

> Não temos o desenho exato da infra da FIAP — o abaixo é uma **hipótese** de implantação, não um plano confirmado. Cada item precisa ser validado com o time de TI.

- **Banco:** portar de PostgreSQL para **SQL Server** (provável banco do intranet). O acesso é via Dapper (agnóstico de banco); muda só o SQL específico (tipos de rede, enums, `ON CONFLICT`). *(a confirmar)*
- **Autenticação:** trocar o stub pela **sessão Entra/SSO** que o intranet já tem (os cookies de auth já existem).
- **WinRM:** confirmar habilitado por **GPO** no parque; criar uma **conta de serviço** (idealmente gMSA) com permissão mínima; WinRM sobre **HTTPS/Kerberos** (não NTLM/workgroup como na demo).
- **Servidor de controle:** subir como **VM Windows no host de virtualização existente**; regras no **firewall de perímetro (FortiGate)** liberando o caminho do servidor até os labs.
- **Ligar (WoL real):** o **PC do professor** (sempre ligado, dentro da L2 da sala) emite o magic packet via WinRM; alternativa: directed-broadcast no switch.
- **Segurança:** anti-replay no health (nonce + janela de tempo). Controle de acesso por andar fica fora do escopo do protótipo (poderia vir de grupos do Entra, se desejado).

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
