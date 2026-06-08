# Decisões Confirmadas — Painel da Monitoria (FIAP)

> Log de decisões que **superam** partes de [`ARQUITETURA.md`](ARQUITETURA.md). É a **fonte de verdade** para os pontos abaixo até a reconciliação final (D7). Decididas com o Anthony em **08/06/2026**.

---

## D-001 · Stack: ASP.NET MVC 5 / .NET Framework **REAL** (Windows)

**Decisão:** espelhar a stack real do intranet de verdade — **ASP.NET MVC 5 + Razor sobre .NET Framework 4.x, em Windows + IIS**. Nada de .NET 8 / Linux.

**Por quê:** fidelidade máxima; o intranet real é exatamente isso (headers confirmaram `X-AspNetMvc-Version: 5.2`). Vende "verdade técnica" na banca.

**Consequências (ripple effects):**
- **Web tier:** EC2 **Windows Server** (IIS + ASP.NET MVC 5 + **SignalR clássico 2.x**). Instância única → *sticky session* trivial.
- **Relay / DB / fake-PCs:** EC2 **Linux** separada (`t4g.small`) com **PostgreSQL (container)** + serviço relay + containers `pwsh` das salas-fake + bridge do WoL-L2. *(Evita forçar Docker-Linux dentro do Windows — separação mais limpa.)*
- **Banco:** **PostgreSQL via Npgsql** (mantido do desenho). Roda no Linux; os tipos `CIDR/INET/MACADDR` sustentam direto a validação de rede do health. *(SQL Server Express seria o "nativo de prod"; fica como nota — não muda nada visível à banca.)*
- **SignalR clássico:** exige a config fina de WebSocket no CloudFront + fallback long-polling → **de-risk no D2** (hello-world WS atrás do CDN), como o doc já previa.
- **Custo:** sobe um pouco (Windows EC2 ~2× Linux). Aceito. **Guarda-corpo reforçado:** AWS Budgets + stop automático às 22h + `terraform destroy` ao fim do dia. *("só precisamos lembrar de desligar a máquina" — Anthony.)*

---

## D-002 · Escopo: os **DOIS módulos** com peso igual

**Decisão:** M1 (**Atendimento ao Aluno**) e M2 (**Salas e Equipamentos**) entram com o **mesmo peso** — não "herói / 2º ato".

**Por quê:** ambos atacam dores reais e juntos formam o pitch completo do "Painel da Monitoria".

**Consequências:**
- Plano de 7 dias **rebalanceado** (abaixo).
- Risco assumido: 2 módulos em 7 dias com 1 dev exige **disciplina de escopo** — cada feature no mínimo demonstrável.
- Os cortes do `ARQUITETURA.md` (estados 6→4, FK de roteamento, HMAC em vez de Ed25519, sem CI/CD, auditoria sem hash-chain) **continuam valendo** — são exatamente o que libera tempo para os dois módulos.

---

## D-003 · Clone do intranet: **COMPLETO**, com salvaguardas de LGPD

**Decisão:** clonar o intranet de verdade (autenticado, estilo HTTrack via Playwright) para **credibilidade máxima** — com **cuidado redobrado com dados sensíveis**.

**Por quê:** credibilidade visual e de pitch ("é o nosso intranet"). O Tech Lead autorizou usar o login do Anthony.

**Salvaguardas (obrigatórias, não-negociáveis):**
1. **Login interativo pelo Anthony** — o Playwright abre um navegador real e ele resolve Entra/MFA. O `storageState.json` (cookies de sessão) é **gitignored** e **nunca** commitado.
2. A **captura inteira fica num diretório gitignored** (`clone-intranet/captura/`). **Nenhuma PII entra no git, jamais.**
3. Para o tema/casca que vai à demo, extrair só **layout, CSS, JS, fontes, logos, estrutura de menu**. Páginas com dados de aluno só se forem necessárias para fidelidade e **sanitizadas/redatadas** antes de qualquer uso versionado.
4. A **demo roda com dados-semente nossos** — jamais com PII real.

**Consequência:** reverte o corte do §8.1 do `ARQUITETURA.md`. **Sessão de clone agendada no D1** (precisa do Anthony na máquina para o login).

---

## Plano de 7 dias — revisado (dois módulos + clone + MVC 5 real)

> Regra-mãe mantida: **demo cedo, demo sempre** — primeiro E2E (feio) no **D4**, não no D7.

| Dia | Foco | Entregável que prova valor |
|---|---|---|
| **D1** | Repo + scaffold (✅ feito hoje) · Infra base Terraform: VPC + **Windows EC2** (IIS + MVC 5 "hello") + **Linux EC2** (Postgres + relay) + 1 subnet-sala + fake-PCs + **stub de auth** + `terraform destroy` testado · **Sessão de clone** (Anthony loga; captura casca + páginas-alvo sanitizadas) | Infra sobe, monitor loga (stub), a rede isola (2× `curl` §7.5), intranet capturado |
| **D2** | Banco (schema §3.6 + seed determinístico) · **Health E2E** (fake-PC → `POST /health/report` **HMAC→ts→IP** → dashboard) · **WS hello-world atrás do CloudFront** (de-risk SignalR) · aplicar o **tema clonado** no `_Layout` | Dashboard com PCs reportando; POST sem HMAC → 401, de fora → 403; WS ok (ou fallback testado) |
| **D3** | **M2 core**: fila outbound + relay long-poll mTLS + **WoL L2 real (2 containers na bridge)** + shutdown (`docker stop` rotulado) + dashboard de sala com ações + **anti-furto** (diff de inventário via fixture) | "Liguei/desliguei a sala pelo painel + o painel detectou o furto" |
| **D4** | **M1 core**: `POST /tickets` (QR deep-link) + fila por andar (FK) + assumir atômico + 4 estados + auditoria + views na Area com tema clonado · **1º ensaio E2E (feio) do M2** | "Chamado da 201 cai só pro monitor do andar 2; ele assume." M2 ensaiado |
| **D5** | **M1 realtime**: chat SignalR monitor↔aluno + ações inline no chat (WoL / health / reset de senha) + botão "Encaminhar ao Suporte" (flag/fake) + `ticket_token` (TTL curto) · fallback long-polling validado | "Resolvi remoto sem subir à sala" — chat dos dois lados |
| **D6** | **Polish dos dois** + RBAC / confirmação dupla nas ações em massa + evidência de isolamento (§7.5) + chat do aluno **mobile-first** + anti-furto redondo · **ensaio E2E completo cronometrado** | Demo dos 2 módulos ponta a ponta, cronometrada |
| **D7** | Buffer + ensaio final + Budgets/stop + teardown → recriar → teardown + slides + roteiro de 5 min · CI/CD só **se sobrar** | Run completo cronometrado + teardown limpo + apresentação pronta |

---

## Decisões menores que tomei (avise se discordar)

- **Repo:** privado `monitoria-fiap` no GitHub `sys0xFF`. Branch + PR, Conventional Commits **sem co-autoria de IA**.
- **Região AWS:** `sa-east-1` (São Paulo) — realismo "Brasil" + latência.
- **Banco:** PostgreSQL (em vez de SQL Server) — justificado em D-001.
- **Split de EC2:** Windows (web/IIS) + Linux (relay/DB/fake-PCs), em vez de tudo numa máquina só.
