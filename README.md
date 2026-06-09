# Painel da Monitoria — FIAP

> Solução do hackathon interno da FIAP (Monitoria). Um **Painel da Monitoria** embutido no intranet, com dois módulos que atacam as dores diárias do setor.

🔒 **Repositório privado e confidencial.** Uso interno FIAP. **Nenhum dado pessoal de aluno (PII) deve ser commitado** — ver [salvaguardas de LGPD](docs/DECISOES.md#d-003--clone-do-intranet-completo-com-salvaguardas-de-lgpd).

## Os dois módulos

| | **M1 — Atendimento ao Aluno** | **M2 — Salas e Equipamentos** |
|---|---|---|
| **Dor** | Chamados caem num chat do Teams "tudo-pra-todos"; monitor precisa ir à sala e interromper a aula | WoL/shutdown manual sala a sala; defeitos invisíveis; roubo de componentes |
| **Solução** | Fila roteada **por andar** + **chat em tempo real** monitor↔aluno; resolve remoto o que der | Dashboard por sala: ligar (WoL) / desligar / **health check sem agente** + **detecção de furto** |

Tudo respeita o constraint de rede real (salas isoladas) via uma arquitetura **pull-only auditável**: o monitor nunca fala direto com o servidor nem com a sala.

## Stack

- **App:** ASP.NET MVC 5 + Razor (.NET Framework 4.x) — espelha a stack real do intranet · **SignalR** (chat) · IIS/Windows
- **Banco:** PostgreSQL · **Infra:** AWS (`sa-east-1`), Terraform · **Agente:** PowerShell zero-install (GPO)
- **Demo:** salas simuladas com containers `pwsh`; WoL L2 real entre containers na mesma bridge Docker

## Documentação

- [`docs/ARQUITETURA.md`](docs/ARQUITETURA.md) — arquitetura completa (domínio, API, segurança, infra, protocolo health/WoL)
- [`docs/DECISOES.md`](docs/DECISOES.md) — **decisões confirmadas + plano de 7 dias** (lê este primeiro)
- [`docs/DEMO.md`](docs/DEMO.md) — **roteiro de demonstração** (script de 5 min para a apresentação)
- [`docs/DESAFIOS-PRODUCAO.md`](docs/DESAFIOS-PRODUCAO.md) — **do protótipo à produção**: as dificuldades reais de levar isto pra infra da FIAP (redes/WoL L2, AD/GPO, segurança, escala, LGPD)

## Estrutura

```
app/             Solução ASP.NET MVC 5 (.NET Framework) — intranet + Areas/Monitoria (M1+M2) + SignalR
agent/           Scripts PowerShell zero-install (healthcheck, relay-da-sala) — entregues por GPO
infra/           Terraform da infra de demo na AWS
demo/            Simulação das salas (containers pwsh, bridge WoL L2, fixtures de inventário)
db/              Migrations SQL (Postgres) + seed determinístico
clone-intranet/  Ferramenta de clone autenticado (Playwright) — captura NÃO versionada
docs/            Arquitetura e decisões
```

## Status

✅ **Os dois módulos funcionam ponta a ponta** (rodando em IIS + Postgres, testado E2E):

**M1 — Atendimento ao Aluno**
- QR na mesa do professor → formulário → chamado roteado **por andar**
- Fila do monitor (RBAC por andar) → **assumir** (atômico)
- **Chat em tempo real (SignalR)** monitor ↔ aluno
- Ações de **resolver remoto** (resetar senha / desbloquear / WoL / ver saúde) como mensagem de sistema
- Resolver / Encaminhar ao Suporte (Movidesk)

**M2 — Salas e Equipamentos**
- Dashboard por sala (CPU/RAM/disco/temp/status, em tempo real)
- **Health check** via agente PowerShell zero-install + **HMAC** (rejeita 401 sem assinatura)
- **Detecção de furto** por diff de inventário
- **Ligar (WoL) / Desligar** via **relay pull-only** (o monitor nunca alcança a sala)

🚧 **Pendente:** deploy na AWS (Windows IIS + Linux relay/db/fake-PCs) · slides.

Ver o roteiro de apresentação em [`docs/DEMO.md`](docs/DEMO.md).
