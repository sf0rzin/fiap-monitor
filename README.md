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

🚧 Em desenvolvimento — D1 (scaffold + infra base + clone). Ver o cronograma em [`docs/DECISOES.md`](docs/DECISOES.md).
