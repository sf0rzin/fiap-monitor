<p align="center">
  <img src="docs/branding/ampulex-banner.png" alt="Project Ampulex" width="100%">
</p>

<h1 align="center">Project Ampulex</h1>

<p align="center">
  <strong>Painel da Monitoria — FIAP</strong><br>
  Controle cirúrgico das salas. Toque mínimo. Zero agente.
</p>

---

> Repositório privado e confidencial — uso interno FIAP. Nenhum dado pessoal de aluno (PII) é versionado (ver [salvaguardas de LGPD](docs/DECISOES.md#d-003--clone-do-intranet-completo-com-salvaguardas-de-lgpd)).

## Visão geral

**Project Ampulex** é um **Painel da Monitoria** embutido no **próprio intranet da FIAP** — mesma stack (ASP.NET MVC 5), mesmo login, mesma identidade visual. Ataca as duas dores diárias do setor com dois módulos de peso igual.

O nome vem da *Ampulex compressa*, a vespa-joia que controla seu hospedeiro com **uma única intervenção precisa — sem se instalar nele**. É exatamente o modelo da solução: o servidor controla cada máquina da sala com um comando exato, pelo recurso nativo do Windows (WinRM), **sem nada instalado no endpoint**.

## Os dois módulos

| | M1 — Atendimento ao Aluno | M2 — Salas e Equipamentos |
|---|---|---|
| **Dor** | Chamados caem num chat do Teams "todos veem tudo"; o monitor vai à sala e interrompe a aula | Ligar/desligar manual sala a sala; defeitos invisíveis; furto de componentes |
| **Solução** | Fila roteada por andar + chat em tempo real monitor-aluno; resolve remoto o que der | Painel por sala: ligar / desligar / health sem agente + detecção de furto |

Tudo respeita o constraint de rede real (salas isoladas) por uma arquitetura **pull-only auditável**: o monitor nunca fala direto com o servidor nem com a sala.

## O diferencial: controle agentless

Nada é instalado nas máquinas das salas. Um **servidor de controle** (o único nó que alcança a rede isolada) faz tudo pelo recurso nativo do Windows — o mesmo que um GPO já habilita no parque:

- **Saúde** — lê CPU/RAM/disco de cada PC via WinRM (`Get-CimInstance`). O "agente" saiu da ponta e foi para o servidor.
- **Desligar** — `shutdown` via WinRM (idêntico ao `shutdown -m` que a FIAP já usa).
- **Ligar** — Wake-on-LAN emitido pelo PC do professor (que fica ligado), acionado por WinRM. Na demo AWS, onde não há WoL, a transição de energia é fiel via a API de energia da nuvem.
- **Furto** — diff de inventário; um componente que some dispara alerta.

Argumento central: a FIAP **não precisa instalar nada** — é orquestrar o que ela já tem.

## Arquitetura (resumo)

- **Rede isolada** — cada sala é uma subnet `10.3.SALA.MAQUINA`; só o servidor de controle a alcança (Security Groups encodam isso).
- **Pull-only** — o back enfileira comandos; o servidor de controle **puxa** a fila (`GET /Relay/Fila`), executa e confirma (`POST /Relay/Ack`). O servidor não tem porta de entrada exposta.
- **Least-privilege** — na demo AWS, o controle só pode ligar/desligar instâncias marcadas com a tag `controlavel=true`; nunca toca o resto da infra.
- **Integridade** — todo health é assinado por HMAC-SHA256 sobre o corpo bruto; toda ação é auditada (append-only).
- **SDK compartilhado** — a biblioteca `Monitoria.SalaControl` (.NET Standard 2.0, zero dependências) é referenciada tanto pelo intranet (net48) quanto pelo worker (net8): o mesmo contrato nos dois mundos.

Detalhe completo em [`docs/ARQUITETURA.md`](docs/ARQUITETURA.md).

## Stack

- **App:** ASP.NET MVC 5 + Razor (.NET Framework 4.8) — espelha a stack real do intranet — SignalR (chat) — IIS/Windows
- **Servidor de controle:** worker .NET 8 — WinRM nativo — AWS SDK (energia)
- **Banco:** PostgreSQL 16 — **Infra:** AWS (`sa-east-1`), Terraform
- **Entrega na FIAP:** CloudFront (HTTPS, passa o filtro de rede do campus)

## Status

Os dois módulos funcionam ponta a ponta na AWS, verificados E2E.

**M1 — Atendimento ao Aluno**
- QR na mesa do professor → formulário → chamado roteado por andar
- Fila do monitor (RBAC por andar) → assumir (atômico)
- Chat em tempo real (SignalR) monitor-aluno
- Ações de resolver remoto (resetar senha / desbloquear / ver saúde) como mensagem de sistema
- Resolver / encaminhar ao Suporte (Movidesk)

**M2 — Salas e Equipamentos (agentless, sala Windows real)**
- Painel por sala com saúde real (CPU/RAM/disco) lida por WinRM
- Ligar / desligar por máquina (o PC do professor fica ligado; alunos individualmente)
- Detecção de furto por diff de inventário
- Isolamento + least-privilege + auditoria

## Documentação

- [`docs/ARQUITETURA.md`](docs/ARQUITETURA.md) — arquitetura completa (domínio, API, segurança, infra, protocolo)
- [`docs/DECISOES.md`](docs/DECISOES.md) — decisões confirmadas e plano
- [`docs/DEMO.md`](docs/DEMO.md) — roteiro de demonstração (script da apresentação)
- [`docs/QA-BANCA.md`](docs/QA-BANCA.md) — respostas para as perguntas da banca
- [`docs/DESAFIOS-PRODUCAO.md`](docs/DESAFIOS-PRODUCAO.md) — do protótipo à produção (redes/WoL, AD/GPO, segurança, escala, LGPD)

## Estrutura

```
app/             Solução ASP.NET MVC 5 (intranet + Monitoria + SignalR)
                 + Monitoria.SalaControl (SDK) + Monitoria.ControlWorker (worker .NET 8)
agent/           Scripts de referência (health, relay)
infra/           Terraform da infra de demo na AWS + scripts de deploy (SSM)
db/              Migrations SQL (Postgres) + seed determinístico
clone-intranet/  Ferramenta de clone autenticado (captura NAO versionada)
docs/            Arquitetura, decisões, demo, Q&A, branding
```
