# Arquitetura — Painel da Monitoria (FIAP)

> ⚠️ **ATUALIZAÇÃO (08/06):** três decisões do Anthony **superam** partes deste documento — ver **[`DECISOES.md`](DECISOES.md)**. Em resumo: **(1)** stack = **ASP.NET MVC 5 / .NET Framework real em Windows EC2** (não Linux/.NET 8); **(2)** **os dois módulos com peso igual** (não "M2 herói / M1 2º ato"); **(3)** **clone completo do intranet** (não cortado), com salvaguardas de LGPD. As seções **7, 8 e 10** abaixo são revisadas em `DECISOES.md`.

> **Documento de arquitetura unificado (VERSÃO FINAL)** · Hackathon interno FIAP (Monitoria) · Autor: Anthony Sforzin · Data: 2026-06-08 · Prazo: 1 semana (**1 dev + IA**; tokens abundantes, tempo escasso) · Repo privado · PT-BR · Conventional Commits sem co-autoria de IA.
> **Stack-alvo confirmada** (inspeção de headers de `intranet.fiap.com.br`, 08/06/2026): **ASP.NET MVC 5 + Razor (.cshtml) sobre .NET Framework** (`X-AspNetMvc-Version: 5.2`), anti-forgery `__RequestVerificationToken`, `X-Frame-Options: SAMEORIGIN`, SSO via Entra ID (`/intranet/ssologin`, SSPR em `aka.ms/sspr`). Ambiente Microsoft/Entra. Não é SPA nem .NET Core.
> **Princípio editorial desta versão**: passou por revisão adversarial e foi **deliberadamente desinflada**. Onde o plano original era "arquitetura de produção fantasiada de hackathon", esta versão escolhe **M2 como módulo herói**, corta ~40% do over-engineering, e separa com honestidade o que é **protocolo real** do que é **orquestração simulada na nuvem**. As decisões de produção descartadas viram *roadmap*, não código. Ver `## Decisões e Cortes` ao final.

---

## 1. Visão Geral e Pitch

Hoje a monitoria da FIAP opera no improviso: um QR na mesa do professor joga chamados num chat do Teams onde **todos** os monitores recebem **tudo**, e alguém precisa caminhar fisicamente até a sala — mesmo quando o problema é trivial (senha esquecida, conta bloqueada, "PC não liga" = cabo solto, ar-condicionado). Em paralelo, ligar/desligar as salas é manual (Wake-on-LAN sala a sala, shutdown em massa no fim do dia), defeitos de máquina só aparecem tarde ou nunca, e **já houve roubo de componentes** sem ninguém perceber. O resultado é monitor preso no fundo da sala, aula interrompida várias vezes e parque de máquinas às cegas.

O **Painel da Monitoria** é um módulo único embutido no próprio intranet (mesma stack ASP.NET MVC 5, mesmo login Entra, parece nativo) que ataca as duas dores. **Módulo herói — M2 (Salas e Equipamentos)**: dashboard por sala com ligar (WoL), desligar e **health check sem agente .exe instalado** (script entregue por GPO, não pacote), incluindo **detecção de furto de componentes** por diff de inventário. **Módulo secundário — M1 (Atendimento ao Aluno)**: transforma o chat-tudo-pra-todos numa **fila roteada por andar** com **chat em tempo real** monitor↔aluno; o monitor "assume" o chamado e resolve remoto o que der, só subindo à sala quando inevitável.

Tudo respeita o constraint de rede real (salas isoladas; só o servidor/relay as alcança) através de uma arquitetura **pull-only auditável** onde o monitor nunca fala direto com a sala nem com o servidor. Entregamos uma **demo ponta a ponta na AWS** (cost-aware, ~US$1 no total) que prova o **protocolo** de WoL/shutdown/health/anti-furto rodando de verdade, com a ressalva honesta de §6 e §7 sobre o que é L2-real (bridge Docker) vs. orquestração entre salas.

> **Sequenciamento de escopo (decisão tomada no D1, não no D7)**: **M2 é o herói** (mais visual, mais diferenciado, menos dependente de telas pixel-perfect). **M1 é o segundo ato** — entregue se a infra-base subir a tempo. Se o tempo apertar, a demo de M2 sozinha já é vendável.

---

## 2. Os Dois Módulos (resumo)

| | **M2 — Salas e Equipamentos** (HERÓI) | **M1 — Atendimento ao Aluno** (2º ato) |
|---|---|---|
| **Público** | Monitor | Aluno/Professor ↔ Monitor |
| **Entra por** | Menu "Monitoria" no intranet | QR da mesa / deep-link / mockup login Windows |
| **Core** | Dashboard por sala: WoL / shutdown / health | Fila roteada **por andar** + chat realtime |
| **Resolve** | Controle de energia + saúde + anti-roubo | Triagem remota, sem interromper aula |
| **Dor atacada** | WoL manual, defeitos invisíveis, roubo | Chat Teams tudo-pra-todos; ir à sala sempre |
| **Decisão-chave** | Comando monitor→back→relay→sala; nada de .exe nos PCs | Roteamento `sala→andar→monitor vigente`; só "assume" grava dono |

> **Resolução da colisão de nome** (já existe "Chamados" = Monitor→Suporte no intranet): nosso M1 chama-se **"Atendimento ao Aluno"** (zero sobreposição lexical). O "Chamados" legado permanece intocado e é alcançado só via **escalonamento** (na demo, um botão "Encaminhado ao Suporte" — ver §8). Guarda-chuva de menu: **Monitoria → Salas e Equipamentos (M2) + Atendimento ao Aluno (M1)**. *Justificativa: renomear o legado é politicamente caro (outro time); nomear o nosso é decisão que controlamos.*

---

## 3. Modelo de Domínio e Dados

### 3.1 Decisão de persistência (simplificada na revisão)

**Um único store: PostgreSQL em container** (na EC2 relay/back), fonte de verdade para tudo. O DynamoDB foi **cortado**: a justificativa original ("centenas de PCs × ping/5min") **não existe na demo** (serão ~5–10 containers fake), e dois data-paths dobram código, IAM e superfície de bug. A telemetria de health vira uma tabela Postgres comum com índice; o histórico de escala fica como *roadmap* no pitch.

| Perfil | Tecnologia | Por quê |
|---|---|---|
| **Tudo** (chamados, salas, monitores, comandos, mensagens, estado das máquinas, **telemetria de health**) | **PostgreSQL em container** (na EC2 relay/back) | FKs, ACID, um só data-path; volume da demo é trivial |

O **último** health de cada máquina fica em `health_snapshot_atual` (leitura barata do dashboard); o histórico vai em `health_snapshot` (tabela append-only + índice por `(maquina_id, coletado_em)`). Se algum dia o volume exigir série temporal dedicada, **aí** se reintroduz DynamoDB — está no roadmap, não no sprint.

### 3.2 Entidades

- **Organização/pessoas**: `usuario` (identidade Entra **ou stub de auth na demo** — ver §5) + `usuario_papel` (RBAC) · `andar` · `sala` (rede isolada, IP do professor `.100`) · roteamento por andar **via FK simples** `andar.monitor_atual_id` (ver 3.3).
- **M2 (herói)**: `maquina` (IP+MAC, **id UUID é a chave de rota**) · `comando_maquina` (estados) · `health_snapshot_atual` + `health_snapshot` · `inventario_componente` (anti-roubo) · `servidor_relay` + `relay_sala`.
- **M1**: `chamado` (estados simplificados) · `categoria_problema` · `chamado_evento` (auditoria append-only) · `conversa` + `mensagem_chat`.
- **Transversal**: `allowlist_rede` (netblocks FIAP) · `qrcode_sala` · `auditoria` (append-only simples).

### 3.3 Regra de roteamento por andar (núcleo do M1) — simplificada

`chamado.sala_id → sala.andar_id → andar.monitor_atual_id → usuario(monitor)`. **A vigência temporal de plantão e o constraint `EXCLUDE USING gist` foram cortados**: ninguém na banca testa overlap de plantões em 7 dias. Uma **FK `andar.monitor_atual_id`** resolve a demo — trocar de plantão é um `UPDATE`. O dono do chamado **não** é fixado na criação; só ao **assumir** grava-se `monitor_assumiu_id`. Fallback: andar sem monitor → fila global `sem_roteamento`. *(A modelagem temporal de plantões fica no roadmap.)*

> **IP ↔ sala**: a fórmula `10.3.{20+andar}.{maquina}` e os exemplos do enunciado (201→`10.3.21.100`, 202→`10.3.22.100`) **divergem entre si**. **Decisão: TABELA de configuração `sala.netblock_cidr`/`sala.ip_professor`, NUNCA cálculo hard-coded.** A fórmula é só semente; a verdade é a coluna. (A confirmar no levantamento real — §11.)

### 3.4 Máquina de estados — `chamado` (reduzida a 4 estados)

```
ABERTO ──assumir──► EM_ATENDIMENTO ──resolver──► RESOLVIDO
  │                       │
  │ cancelar/timeout      │ encaminhar (botão "ao Suporte"; status fica EM_ATENDIMENTO com flag)
  ▼
CANCELADO
```
Reduzido de 6 para **4 estados** (`aberto`, `em_atendimento`, `resolvido`, `cancelado`). `ASSUMIDO`/`EM_ATENDIMENTO` fundidos (assumir já abre atendimento); `ESCALADO_PARA_SUPORTE` vira **flag + evento de auditoria** (a ponte com o legado é fora de escopo — vira botão fake, ver §8). **Validação na aplicação** (camada de serviço), não em `CHECK` constraints elaborados: só o monitor do andar (ou admin) assume; toda transição grava `chamado_evento`.

### 3.5 Máquina de estados — `comando_maquina` (mantida — é o coração de M2)

```
ENFILEIRADO ──(back autoriza)──► ENVIADO ──relay ACK──► EXECUTADO
     │ rejeitado (autz/IP/sala)      │ erro              │ sem ACK (deadline)
     ▼                              ▼                    ▼
  REJEITADO                       FALHOU              TIMEOUT
```
Tipos: `wol`, `shutdown`, `reboot`, `health_on_demand`. O monitor **nunca** fala com o servidor: `solicitante_id`(monitor) → back autoriza → `servidor_relay_id` executa. Idempotência por `id`; `deadline_at` detecta timeout. *(Este é o módulo herói — aqui os estados ficam.)*

### 3.6 Schema SQL (essencial, já simplificado)

```sql
CREATE TYPE chamado_status_enum AS ENUM ('aberto','em_atendimento','resolvido','cancelado');
CREATE TYPE comando_status_enum AS ENUM ('enfileirado','enviado','executado','falhou','timeout','rejeitado');
CREATE TYPE comando_tipo_enum   AS ENUM ('wol','shutdown','reboot','health_on_demand');

CREATE TABLE usuario (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  entra_oid TEXT UNIQUE, email CITEXT UNIQUE NOT NULL, nome TEXT NOT NULL,
  ra TEXT, ativo BOOLEAN NOT NULL DEFAULT TRUE, criado_em TIMESTAMPTZ NOT NULL DEFAULT now());
CREATE TABLE usuario_papel (
  usuario_id UUID REFERENCES usuario(id) ON DELETE CASCADE,
  papel TEXT NOT NULL CHECK (papel IN ('aluno','professor','monitor','admin_suporte')),
  PRIMARY KEY (usuario_id, papel));

CREATE TABLE andar (
  id SMALLINT PRIMARY KEY, numero SMALLINT UNIQUE NOT NULL, predio TEXT NOT NULL DEFAULT 'principal',
  monitor_atual_id UUID REFERENCES usuario(id));   -- ROTEAMENTO: FK simples, sem vigência temporal

CREATE TABLE sala (
  id INT PRIMARY KEY, numero INT UNIQUE NOT NULL, andar_id SMALLINT NOT NULL REFERENCES andar(id),
  netblock_cidr CIDR NOT NULL UNIQUE, ip_professor INET NOT NULL);   -- IP é tabela, não fórmula

CREATE TABLE chamado (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  codigo TEXT UNIQUE NOT NULL,
  solicitante_id UUID REFERENCES usuario(id), solicitante_nome TEXT NOT NULL,
  sala_id INT NOT NULL REFERENCES sala(id), categoria_id SMALLINT,
  titulo TEXT NOT NULL, descricao TEXT, prioridade TEXT NOT NULL DEFAULT 'media',
  status chamado_status_enum NOT NULL DEFAULT 'aberto',
  monitor_assumiu_id UUID REFERENCES usuario(id),
  encaminhado_suporte BOOLEAN NOT NULL DEFAULT FALSE,   -- "ponte" legado = flag (botão fake na demo)
  origem TEXT NOT NULL DEFAULT 'web',
  aberto_em TIMESTAMPTZ NOT NULL DEFAULT now(), assumido_em TIMESTAMPTZ, resolvido_em TIMESTAMPTZ);
CREATE INDEX idx_chamado_fila ON chamado(status, prioridade, aberto_em);

CREATE TABLE conversa (id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  chamado_id BIGINT UNIQUE NOT NULL REFERENCES chamado(id) ON DELETE CASCADE,
  aberta_em TIMESTAMPTZ NOT NULL DEFAULT now(), encerrada_em TIMESTAMPTZ);
CREATE TABLE mensagem_chat (id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  conversa_id BIGINT NOT NULL REFERENCES conversa(id) ON DELETE CASCADE,
  autor_id UUID REFERENCES usuario(id), autor_nome TEXT NOT NULL, autor_papel TEXT,
  corpo TEXT NOT NULL, client_msg_id TEXT, enviada_em TIMESTAMPTZ NOT NULL DEFAULT now(), lida_em TIMESTAMPTZ);
CREATE INDEX idx_mensagem_conversa ON mensagem_chat(conversa_id, enviada_em);

CREATE TABLE servidor_relay (id UUID PRIMARY KEY DEFAULT gen_random_uuid(), nome TEXT NOT NULL,
  online BOOLEAN NOT NULL DEFAULT FALSE, ultimo_ping TIMESTAMPTZ);
CREATE TABLE relay_sala (relay_id UUID REFERENCES servidor_relay(id) ON DELETE CASCADE,
  sala_id INT REFERENCES sala(id) ON DELETE CASCADE, PRIMARY KEY (relay_id, sala_id));

CREATE TABLE maquina (id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  sala_id INT NOT NULL REFERENCES sala(id), numero_na_sala SMALLINT NOT NULL,
  papel TEXT NOT NULL DEFAULT 'aluno', hostname TEXT, ip INET NOT NULL UNIQUE, mac MACADDR NOT NULL UNIQUE,
  patrimonio TEXT, ativa BOOLEAN NOT NULL DEFAULT TRUE, ultimo_health_id BIGINT,
  UNIQUE (sala_id, numero_na_sala));

CREATE TABLE health_snapshot_atual (id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  maquina_id UUID UNIQUE NOT NULL REFERENCES maquina(id) ON DELETE CASCADE,
  coletado_em TIMESTAMPTZ NOT NULL, online BOOLEAN NOT NULL, cpu_pct REAL, mem_pct REAL,
  disco_livre_gb REAL, temp_cpu_c REAL, uptime_seg BIGINT, componentes_ok BOOLEAN, alerta TEXT);

-- histórico (substitui o DynamoDB cortado): tabela append-only + índice
CREATE TABLE health_snapshot (id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  maquina_id UUID NOT NULL REFERENCES maquina(id) ON DELETE CASCADE,
  coletado_em TIMESTAMPTZ NOT NULL, online BOOLEAN NOT NULL, cpu_pct REAL, mem_pct REAL,
  disco_livre_gb REAL, temp_cpu_c REAL, uptime_seg BIGINT, payload JSONB);
CREATE INDEX idx_health_hist ON health_snapshot(maquina_id, coletado_em DESC);

CREATE TABLE inventario_componente (id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  maquina_id UUID NOT NULL REFERENCES maquina(id) ON DELETE CASCADE,
  tipo TEXT NOT NULL, identificador TEXT, esperado BOOLEAN NOT NULL DEFAULT TRUE,
  detectado_em TIMESTAMPTZ, presente BOOLEAN, UNIQUE (maquina_id, tipo, identificador));

CREATE TABLE comando_maquina (id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  maquina_id UUID REFERENCES maquina(id), sala_id INT REFERENCES sala(id),
  tipo comando_tipo_enum NOT NULL, status comando_status_enum NOT NULL DEFAULT 'enfileirado',
  solicitante_id UUID NOT NULL REFERENCES usuario(id), servidor_relay_id UUID REFERENCES servidor_relay(id),
  payload JSONB, resultado JSONB, erro_msg TEXT, nonce TEXT, expira_em TIMESTAMPTZ,
  criado_em TIMESTAMPTZ NOT NULL DEFAULT now(), enviado_em TIMESTAMPTZ, finalizado_em TIMESTAMPTZ,
  deadline_at TIMESTAMPTZ, CONSTRAINT chk_alvo CHECK (maquina_id IS NOT NULL OR sala_id IS NOT NULL));
CREATE INDEX idx_comando_pendente ON comando_maquina(status, criado_em) WHERE status IN ('enfileirado','enviado');

CREATE TABLE allowlist_rede (id SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  cidr CIDR UNIQUE NOT NULL, descricao TEXT, ativo BOOLEAN NOT NULL DEFAULT TRUE);

CREATE TABLE auditoria (id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  ts TIMESTAMPTZ NOT NULL DEFAULT now(), ator TEXT, acao TEXT NOT NULL, sala_id INT, alvo_ip INET,
  decisao TEXT NOT NULL, motivo TEXT, comando_id BIGINT, resultado TEXT, ip_origem INET, request_id TEXT);
```
*(Removidos da versão anterior: `btree_gist`, `EXCLUDE USING gist`, `atribuicao_monitor_andar`, `escalonamento_suporte`, `chave_pub` do relay, hash encadeado. Mantidos `CIDR/INET/MACADDR/CITEXT` porque são tipos nativos do Postgres que custam zero esforço e tornam a validação de rede trivial.)*

---

## 4. API e Realtime

**Convenções**: `application/json; charset=utf-8`; timestamps ISO-8601 UTC; **IDs inteiros/`bigint` simples** (ULID adiado — ver Cortes); prefixo `/api/monitoria/v1`. Envelope de erro `{ "erro": { "codigo", "mensagem", "trace_id" } }`.

### 4.1 Autenticação (três sujeitos)

| Sujeito | Mecanismo | Escopo |
|---|---|---|
| **Aluno/Professor** | `ticket_token` (JWT efêmero na criação do chamado, `aud=ticket`, **TTL curto + expira ao resolver**) | só o próprio chamado: ler, enviar msg, marcar lido, confirmar resolução |
| **Monitor** | **Demo: stub de auth com role** (login fake → cookie de sessão + claim de andar). **Prod: sessão Entra** (`__Host-fiap_sess`) | fila do **seu andar**; admin = todos |
| **Agente boot / Relay (M2M)** | health: validado por **HMAC** (peso principal) + IP de origem (1ª camada); relay: long-poll mTLS | só `POST /health/report` e canal relay |

> **Stub de auth do monitor (bloqueador resolvido no D1)**: a conta AWS de estudante **não terá Entra**. A demo usa um **login fake** que injeta um usuário-monitor com `andar` e `role` numa sessão. É a mesma interface que o PEP do back consome — em prod, troca-se o provedor por Entra sem tocar a autorização. **Sem isto, nenhuma tela de monitor funciona** — por isso entra no D1.

Regra transversal: **403 vs 404** — monitor que acessa recurso de outro andar recebe `403 forbidden_floor` (o recurso existe). Autorização é **sempre** re-derivada do token no back, nunca de parâmetro do cliente (anti confused-deputy). **`ticket_token` é mitigado** com TTL curto, expiração ao resolver e rate-limit por sala (mitigação de spam de QR — ver §5.5).

### 4.2 REST — Atendimento ao Aluno (M1)

```
POST   /tickets                      (público, rate-limited p/ sala; deriva andar da sala; retorna ticket_token + ws_url)
GET    /tickets                      (monitor; filtra pelo andar; ?status=&mine=&prioridade=)
GET    /tickets/{id}
POST   /tickets/{id}/assumir         (atômico/lock otimista; 409 se já assumido; 403 fora do andar)
GET    /tickets/{id}/mensagens
POST   /tickets/{id}/mensagens       (autor inferido do token; client_msg_id p/ dedupe; dispara WS)
POST   /tickets/{id}/leitura
POST   /tickets/{id}/resolver        (monitor resolve OU solicitante confirma)
POST   /tickets/{id}/encaminhar      (marca encaminhado_suporte=true + evento; botão "ao Suporte" — sem integração real)
POST   /tickets/{id}/cancelar
```

### 4.3 REST — Salas e Equipamentos (M2 — herói)

```
GET    /rooms                              (monitor: só salas do seu andar)
GET    /rooms/{sala}/machines
GET    /machines/{maquina_id}              (UUID na rota, NÃO o IP; IP é atributo, não identidade)
POST   /rooms/{sala}/wol                    (202; assíncrono; resultado por máquina via WS)
POST   /rooms/{sala}/shutdown              (202; modo graceful|forcado; atraso_s; forcado exige role coordenador)
GET    /commands/{comando_id}              (polling/fallback do WS)
POST   /health/report                      (validado por HMAC+IP; ver §6 e nota de ingress em §7)
GET    /rooms/{sala}/health/historico      (lê tabela health_snapshot no Postgres)
```
Princípio: WoL/shutdown sempre **back autoriza → relay executa**; o dashboard nunca fala com a sala. **`/machines/{maquina_id}` usa UUID** (corrigido: IP é frágil como identificador — DHCP/reuso/spoof).

### 4.4 Realtime — SignalR

**SignalR no app ASP.NET MVC 5** (same-origin, nativo da stack confirmada, sem infra serverless nova). **Fallback long-polling é requisito de demo, não nice-to-have** — porque WebSocket atrás de CloudFront é o item de maior risco ao vivo.

> **RISCO ANTECIPADO (testar no D2, não no D5)**: SignalR clássico (não Core) exige **sticky sessions** (trivial com 1 EC2) e o **CloudFront precisa de config específica** para WebSocket (origin protocol, `/signalr` sem cache, timeouts altos); senão cai pra long-polling silenciosamente. Há ainda fricção de `jquery.signalR`. **Plano B testado**: modo "demo local" sem CloudFront (acesso direto à EC2) como rede de segurança. Fazer um "hello-world WS através do CloudFront" no **D2**.

Canais (hubs/groups) e eventos:

| Canal | Quem assina | Eventos |
|---|---|---|
| `ticket:{id}` | monitor dono + solicitante | `mensagem.nova`, `mensagem.lida`, `digitando`, `presenca.*` |
| `fila:andar:{n}` | monitores do andar | `ticket.novo`, `ticket.assumido`, `ticket.resolvido`, `ticket.cancelado` |
| `sala:{sala}` | monitores do andar da sala | `comando.despachado`, `comando.resultado`, `comando.concluido`, `maquina.energia`, `maquina.saude`, `maquina.alerta` |

O **envio** de mensagem é por REST (persistência + idempotência por `client_msg_id`); o SignalR só **propaga**. Autorização de canal checada no servidor.

### 4.5 Canal relay (interno, não exposto ao monitor)

O back mantém uma **fila outbound**; o relay faz **long-poll mTLS** dela (§5). Back→relay: `executar_comando {comando_id, acao, sala, ips[], params}`. Relay→back: `comando_resultado` via `POST /relay/ack`.

---

## 5. Segurança e Relay + Threat Model

### 5.1 Trust boundaries

```
ZONA 1 Cliente (browser monitor/aluno) — NÃO CONFIÁVEL
   │ HTTPS + stub-auth/Entra (monitor) / ticket_token (aluno)
ZONA 2 Back-end Intranet — PDP/PEP CENTRAL  (valida sessão · RBAC por andar · assina comando (HMAC) · enfileira · audita · valida HMAC+IP do health)
   │ O RELAY PUXA (pull). O back NUNCA inicia conexão de saída p/ o relay.
ZONA 3 Servidor-relay — único com rota às salas  (long-poll mTLS da fila · verifica assinatura · executa WoL/shutdown/health)
   │ 10.3.{andar}.x  — broadcast por sala
ZONA 4 Salas isoladas (switch/VLAN por sala)  (PCs rodam script de boot via GPO → POST health · recebem WoL/shutdown)
```

**Princípio-chave**: monitor nunca fala com o relay; o back nunca abre conexão para o relay. Toda travessia de fronteira é **pull iniciado pela zona mais interna** → elimina SSH/RDP/porta de entrada no relay.

### 5.2 Transporte do comando — pull-only long-poll (mantido; é barato e vende segurança)

O relay abre `GET /relay/fila?servidor_id=` (hold ~25s, mTLS); o back devolve comandos pendentes e marca `em_processamento`; o relay confirma com `POST /relay/ack {id, resultado}`. Sem ACK no timeout → volta à fila (backoff); após N tentativas → dead-letter auditada. *Justificativa: zero porta de entrada no nó mais sensível, espelha o constraint on-prem, e centraliza RBAC+auditoria. O pull-only custa pouco esforço e é o argumento de segurança mais forte da apresentação — fica.*

### 5.3 RBAC por andar (coração da regra)

Decisão **no back** (PDP), nunca no front (que só esconde botões). `andar_alvo = sala→andar (via tabela)`; `permitir SE andar_alvo == monitor.andar OU role=coordenador`. **Ações em massa** (sala/andar inteiro) = role `coordenador` + confirmação dupla + rate-limit (não desligar sala durante aula). **Separação de deveres**: resetar senha (M1) ≠ comandar máquina (M2).

### 5.4 Assinatura de comando — HMAC compartilhado (simplificado de Ed25519/mTLS)

Envelope `{ id, ts, expira(TTL 60s), nonce, acao, sala, alvo_ip, monitor_id, sig }`, **`sig = HMAC-SHA256` com segredo compartilhado back↔relay**. Anti-replay: cache de `id`/`nonce` executados no relay (TTL = janela); idempotência por `id`. `alvo_ip` validado contra o netblock da sala. *Ed25519 + mTLS bidirecional foram **descartados na implementação** (são um capítulo de cripto; mTLS entre back e relay no mesmo EC2 é teatro). **A assinatura assimétrica permanece como recomendação de produção no threat model** — onde vende bem — mas a demo entrega o HMAC, que cobre ~90% da narrativa.*

### 5.5 Health: por que IP sozinho é fraco, como reforçar, e a pegadinha do proxy

**IP é cosmético; o HMAC carrega o peso.** IP prova "estou na rede certa", não "sou agente autorizado e meu payload é íntegro" — dentro da própria VPC, qualquer container comprometido na subnet manda health com IP válido da subnet. **Defesa em profundidade** — aceita só se, **nesta ordem**:

1. **HMAC-SHA256 válido sobre o raw body** (peso principal — recalculado **antes de qualquer parse**; reserializar quebra a assinatura) → senão **401**;
2. `ts` fresco (±5 min) **E** `nonce`/(hostname,ts) novo (anti-replay) → senão **409**;
3. `IP ∈ netblock da sala` (camada de rede, **complementar**, não suficiente) → senão **403**;
4. rate-limit ok **E** schema estrito;
5. persiste + diff de inventário → alerta → `200 {ok, next_in_s}`.

> **PEGADINHA DE INGRESS (corrigida)**: se o health POST passasse por CloudFront, `sourceIP` no back seria o **IP do CloudFront**, não `10.3.x.y`, e a checagem de IP **falharia 100% das vezes**. Por isso o **caminho de health NÃO passa pelo CloudFront**: os PCs (subnets privadas, sem NAT) postam **direto na EC2 relay/back pela rede interna da VPC** (ver §7.2/§7 nota de ingress). Logo há **dois ingress distintos**: dashboard do monitor via CloudFront; health via rede interna. O `sourceIP` que o back valida é o IP real da subnet. *(Validar este fluxo de IP **antes** de codar o D2 — §11.)*

Segredo HMAC: **um segredo compartilhado** distribuído por GPO (HMAC por-máquina via HKDF + rotação de 2 segredos foram **cortados** → roadmap). Health é **write-only, baixo privilégio, nunca dispara ação destrutiva**.

### 5.6 Threat Model (STRIDE) — top mitigações (versão demo)

| # | Ameaça | Mitigação (na demo) | Recomendação de prod |
|---|---|---|---|
| T1 | Spoofing de IP no health | **HMAC** (peso) + nonce + ts + rate-limit; IP é 1ª camada; health não dispara ação | HMAC por-máquina (HKDF) |
| T2 | Replay de WoL/shutdown | `id`+`nonce`+`expira`(TTL 60s) + cache de IDs; idempotência | — |
| T3 | Injeção/adulteração na fila | Envelope **HMAC**; relay verifica antes de executar; valida `alvo_ip ∈ sala` | **Ed25519** (relay só com pública) |
| T4 | Shutdown/WoL em massa (abuso) | role coordenador + confirmação dupla + rate-limit + kill-switch | janela de horário |
| T5 | Insider (monitor fora do andar) | RBAC por andar no back; separação de deveres; auditoria append-only; alertas | — |
| T6 | SSH/inbound exposto no relay | **Pull-only**: relay só faz saída; zero porta inbound; mTLS na fila | — |
| T7 | Roubo de token | TTL curto; `aud/iss/exp`; RBAC limita ao andar; (prod: MFA na policy Entra) | MFA |
| T12 | Spam/flood de chamados via QR | `ticket_token` TTL curto + expira ao resolver + rate-limit por sala | captcha/turnstile |
| T9 | Comprometimento do relay | least privilege; monitorar volume | assinatura **assimétrica** |
| T15 | Repúdio / falta de trilha | Auditoria **append-only** (allow **e** deny) | hash encadeado / SIEM |
| T16 | Confused deputy no back | Autorização sempre re-derivada do token; nunca confiar em `monitor_id`/`andar` do cliente | — |

### 5.7 Auditoria (transversal — simplificada)

Todo allow **e** deny gera registro append-only na tabela `auditoria` `{ ts, ator, acao, sala, alvo_ip, decisao, motivo, comando_id, resultado, ip_origem, request_id }`. **Hash encadeado cortado** (vira roadmap/SIEM). Alertas: comando fora de andar, ação em massa, pico de health de um host, nonce quebrado, taxa de NEGADO elevada.

---

## 6. Protocolo Health-Check / WoL / Shutdown

**Restrição-mãe**: **nenhum pacote .exe/MSI é instalado** nos PCs — apenas `powershell.exe` + script versionado entregue por **GPO/Scheduled Task**. Coleta é **push** (PC→API); a API nunca entra no PC.

> **HONESTIDADE TÉCNICA (declarada de propósito, antes que a banca aponte)**: chamamos isto de "sem agente" no sentido de **sem software instalado/empacotado** — mas há, sim, **um script PowerShell persistente** rodando como SYSTEM via Scheduled Task. É um "agente leve/sem-instalação", não "ausência de agente". E na **demo AWS, WoL e shutdown reais do Windows não são reproduzíveis** (a VPC não entrega broadcast L2; containers não têm BIOS/`shutdown.exe` do Windows). Por isso **separamos explicitamente** o *protocolo real* (demonstrável) da *orquestração entre salas* (simulada) — ver 6.3/6.4.

### 6.1 Health-check — coleta (zero-install, CIM)

Coletar via `Get-CimInstance` (não WMI legado): identidade (`hostname`, `ip`, `mac`), carga (`cpu_pct`, `ram_uso_pct`, `disco_livre_gb`, `uptime`, `usuario_logado`), e **inventário com seriais para anti-roubo**: CPU (`Win32_Processor`: cores, ProcessorId), RAM (`Win32_PhysicalMemory`: capacidade+serial+part por pente), GPU (`Win32_VideoController`), disco (`Win32_DiskDrive`: serial), chassi (`Win32_BIOS.SerialNumber`, `SMBIOSAssetTag`). Temperatura best-effort (`MSAcpi_ThermalZoneTemperature`; `null` quando indisponível).

**Detecção de furto** = back guarda baseline por host e **faz diff** a cada POST: pente de RAM que sumiu (capacidade↓, serial desaparece), disco com serial trocado, GPU dedicada que sumiu, cores↓ → **alerta de possível furto** (e **não** atualiza baseline automaticamente — só com aprovação do Suporte).

> **LIMITAÇÃO REAL do anti-furto (declarada)**: seriais de RAM/disco via WMI frequentemente vêm **vazios, duplicados ou genéricos** em hardware OEM, e "16→8 GB" também dispara em **manutenção legítima ou leitura WMI intermitente**. Em prod, **o desafio real é a taxa de falso-positivo**, mitigada por "modo manutenção" + aprovação humana antes de re-baseline. **Na demo (fixtures JSON editáveis) o diff funciona de forma limpa e determinística** — é uma prova de conceito do mecanismo, não um detector pronto para produção.

### 6.2 Envio e assinatura

`Invoke-RestMethod` POST JSON, **HMAC-SHA256 sobre os bytes UTF-8 exatos do corpo**, header `X-FIAP-Signature: sha256=<hex>`. Back recalcula sobre o **raw body** (antes de qualquer parse). Segredo `FIAP_HC_SECRET` via GPO Preferences (env var de máquina). Ordem de validação no back: **HMAC → ts/nonce → IP → rate-limit → persiste+diff → 200** (ver §5.5).

**Cadência**: 1 envio no boot (Scheduled Task `At startup`) + a cada **5 min** (Repetition), com **jitter 0–30s** (não estourar a API quando uma sala liga junto). Dashboard marca **OFFLINE** se >12 min sem POST. *Scheduled Task, não loop infinito: sobrevive a logoff, roda como SYSTEM sem janela, entregue pela mesma GPO.*

### 6.3 WoL — onde o magic packet realmente nasce, e como sai da sala

O magic packet é **broadcast L2** que **não roteia** entre sub-redes: ele **tem que nascer dentro do broadcast domain da sala**. O monitor/back está **fora** da sala — então o pacote **não pode** ser enviado de fora. A solução é **delegar a emissão a um nó que já vive na L2 da sala**:

- **Em produção**: o **PC do professor `.100`** é o **relay-da-sala**. Ele está sempre ligado, já na L2 da sala, roda o mesmo script PowerShell por GPO, e **recebe a ordem por long-poll de saída** (sem porta de entrada). Fluxo completo: `monitor → back (autoriza, assina) → fila outbound → relay-de-borda puxa → repassa ao .100 da sala (que também faz long-poll) → .100 emite o magic packet em broadcast L2 dentro da sala → PC-alvo acorda`. **É assim que o WoL "sai de dentro da sala": ele nasce no `.100`, nunca de fora.** Se `.100` cair, o dashboard mostra "relay da sala offline → WoL indisponível" (relay secundário em prod).
- **O magic packet em si** (função abaixo) é **6×0xFF + 16×MAC = 102 bytes**, UDP broadcast porta 9 — protocolo padrão, idêntico em demo e prod.

```powershell
function Send-WoL([string]$mac){
  $m=($mac -replace '[:\-]',''); $by=for($i=0;$i -lt 12;$i+=2){[Convert]::ToByte($m.Substring($i,2),16)}
  $magic=(,[byte]0xFF*6)+($by*16)                 # 6x FF + 16x MAC = 102 bytes
  $u=New-Object Net.Sockets.UdpClient; $u.EnableBroadcast=$true
  $u.Connect([Net.IPAddress]::Broadcast,9); [void]$u.Send($magic,$magic.Length); $u.Close()
}
```

> **DEMO — o que é real e o que é simulado (corrigido para não enganar a banca)**: a AWS **não entrega broadcast L2** entre subnets/containers de uma VPC, então um magic packet para `255.255.255.255:9` **não tem efeito entre "salas"**. Portanto a demo prova WoL em **dois níveis separados e rotulados**:
> 1. **Protocolo real (L2 verdadeiro)**: **dois containers na MESMA bridge Docker** — um emite o magic packet de 102 bytes com a função acima, o outro **escuta UDP:9 e responde ao "acordar"**. Isto demonstra o *protocolo WoL de verdade*, byte a byte.
> 2. **Orquestração entre salas (simulada)**: o container `.100` da subnet, ao receber a ordem por long-poll, faz `docker start` do container-alvo. Isto **não é WoL** — é a *orquestração* que em prod seria o magic packet cruzando a L2 da sala. **Rotulamos isso explicitamente na demo** ("L2 real na bridge" vs. "orquestração entre salas"), para que nenhuma afirmação seja falsa.

Pré-requisitos via GPO/BIOS-image (não instalação): WoL na BIOS/NIC (`Enable-NetAdapterPowerManagement -WakeOnMagicPacket`), S5+WoL, **Fast Startup desligado**. Fallback documentado: directed-broadcast no switch (se a rede liberar — §11).

### 6.4 Shutdown — sem pacote instalado, como funciona de verdade

**Como o shutdown chega ao PC sem instalar agente nem abrir porta de entrada**: o **próprio PC alvo** já roda o script de boot (GPO/Scheduled Task) que **faz long-poll de saída** ao back/relay. Quando há um comando `shutdown` para aquele host, o PC **recebe na sua própria conexão de saída** e executa **localmente**:

```powershell
shutdown.exe /s /f /t 30 /c "Desligamento agendado pela Monitoria FIAP"  # /t 30 avisa o aluno; /a cancela
```

Não há **WinRM, DCOM nem porta de entrada** — a iniciativa é sempre do PC (pull). "Desligar todos no fim do dia" = back marca `shutdown` para todos os hosts da sala → cada PC pega no próximo poll. **Cuidados**: autorização+log por andar; aviso `/t 30`; comando com `id`+`expira_em` (PC que ligou agora não obedece "desligar" velho); back **coalesce** comandos contraditórios (nunca `wake`+`shutdown` no mesmo host na mesma janela). Variante: `Stop-Computer`/WinRM **se** o parque já tiver WinRM por GPO (§11).

> **DEMO**: como os "PCs" são containers Linux com `pwsh` (sem `shutdown.exe` do Windows), o "desligar" recebido pelo long-poll vira **`docker stop`/encerrar o loop do container**, e o dashboard reflete OFFLINE. **Rotulado como simulação** da orquestração; o *caminho de controle* (pull de saída, autorização, auditoria, idempotência por `id`/`expira_em`) é **idêntico ao de produção** — é exatamente esse caminho que a demo prova.

---

## 7. Infra AWS (Simulação) — diagrama e custo

### 7.1 Princípios

Demo, não produção (sem Multi-AZ/HA). **A rede é a estrela** — e precisa ser **vista** pela banca (ver 7.5). Salas = **subnets privadas distintas** provando isolamento. **Evitar serviços que cobram parados**: sem **NAT Gateway** (~US$32/mês), sem **ALB** (~US$16/mês), sem **RDS gerenciado** (~US$13/mês), **sem DynamoDB** (cortado). Tudo **desligável** (`terraform destroy` — testado no **D2**, não no D7).

### 7.2 Topologia

```
                              INTERNET
            (aluno/professor)            (monitor)
                   │                         │
                   ▼                         ▼
   ┌─────────────────────────────────────────────────────────┐
   │  CLOUDFRONT (1 distrib) + ACM TLS  →  dominio sforzin.dev│
   │   /        → S3 (assets estáticos: _Layout recriado)     │
   │   /, /api  → origin EC2 (ASP.NET MVC 5)                  │
   │   /signalr → origin EC2 (SignalR, sticky, sem cache)     │
   └─────────────────────────────────────────────────────────┘
                   │ (HTTPS regional — DASHBOARD/CHAT do monitor)
   ┌───────────────────────────────────────────────────────────────────┐
   │                 VPC única 10.0.0.0/16 (sa-east-1)                  │
   │ SUBNET PÚBLICA 10.0.0.0/24                                         │
   │ ┌───────────────────────────────────────────────────────────┐     │
   │ │ EC2 "RELAY/BACK" (t4g.small ARM) + Elastic IP             │     │
   │ │  - App intranet ASP.NET MVC 5 + API /api/monitoria/v1     │     │
   │ │  - SignalR (chat) · PostgreSQL em container · fila outbound│     │
   │ │  - relay: long-poll mTLS · valida HMAC+IP do health       │     │
   │ │  - COLETOR de health interno (porta na rede da VPC)       │ ◄── HEALTH entra POR AQUI
   │ └───────────────┬───────────────────────────────────────────┘     │   (rede interna, NÃO CloudFront)
   │   (SÓ o relay tem rota/SG p/ as subnets de sala; monitor NÃO)      │
   │   ┌─────────────┼──────────────┬───────────────┐                  │
   │   ▼             ▼              ▼               ▼                  │
   │ SALA-201       SALA-202       SALA-203   ...  (privadas, SEM rota  │
   │ 10.3.21.0/24   10.3.22.0/24   10.3.23.0/24    0.0.0.0/0 → NAT)    │
   │ .100 PROF      .100 PROF      .100 PROF   ← relay-da-sala/WoL      │
   │ .101.. alunos  .101..         .101..      (containers pwsh OU      │
   │ pwsh: health→POST(interno); long-poll WoL/shutdown   1 EC2 multi-IP)│
   └───────────────────────────────────────────────────────────────────┘
   PERSISTÊNCIA:  PostgreSQL (container, na EC2) — store ÚNICO (DynamoDB cortado)
   IaC: Terraform (state local OU S3) · Deploy: terraform apply + rebuild manual (CI/CD OIDC adiado)
```

> **Dois ingress, de propósito (resolve a incoerência do diagrama anterior)**: (1) **Dashboard/chat do monitor** entra por **CloudFront → EC2** (TLS público). (2) **Health dos PCs** entra **direto na EC2 pela rede interna da VPC** (subnets de sala → SG do relay), **sem passar por CloudFront** — é o que preserva o `sourceIP` real `10.3.x.y` para a validação de §5.5. O coletor de health é uma porta/endpoint da própria EC2 alcançável **só** de dentro da VPC.

**Mapeamento dor real → demo**: switch isolado → subnet privada sem rota de saída; `10.3.{andar}.x` → CIDRs idênticos; `.100`=professor → IP reservado + relay-da-sala; "só servidor alcança salas" → só o SG do relay entra nas subnets; "validar IP do health" → back checa `sourceIP ∈ 10.3.0.0/16` (porque health não passa pelo CDN).

### 7.3 Decisões de componente

- **Fake-PCs**: **containers Linux com `pwsh`** (`mcr.microsoft.com/powershell`) — mesmo script/HMAC/payload de produção; cmdlets `Win32_*` substituídos por **fixtures JSON editáveis** (dá pra "remover" um pente de RAM e disparar o alerta de furto, de forma determinística). **Custo**: começar com **1 EC2 `t4g.small` multi-IP/processos** simulando vários PCs; só "explodir" em instâncias se a banca quiser ver isolamento físico.
- **WoL L2 real**: **dois containers na mesma bridge Docker** para provar o magic packet byte-a-byte (§6.3), separado da orquestração `docker start` entre salas.
- **Relay/back**: **1 EC2 `t4g.small`** acumula back+relay+WoL+Postgres (separável em prod).
- **Front**: **`_Layout` recriado à mão** com Bootstrap genérico (logo/cores aproximadas) em **S3+CloudFront (OAC)**; app MVC server-rendered na EC2 atrás do CloudFront (porta única, evita ALB, TLS via ACM). *(Clone Playwright do intranet **cortado** — ver §8 e Cortes.)*
- **Health API**: as subnets de sala não têm NAT → **a EC2 relay é o coletor interno** (evita VPC Endpoint pago) e preserva o IP de origem.
- **Banco**: **PostgreSQL em container, store único.**
- **IaC**: **Terraform** (`for_each` sobre mapa de salas gera subnets/fake-PCs; `terraform destroy` = teardown total — **testar no D2**).
- **Deploy**: **`terraform apply` local + rebuild manual** (CI/CD OIDC + SSM RunCommand **adiado** para "se sobrar no D7" — não gastar dia em trust policy de IAM).

### 7.4 Custo (sa-east-1, cost-aware)

| Componente | Config | US$/h |
|---|---|---|
| EC2 relay/back | t4g.small | ~0,0184 |
| Fake-PCs (1 EC2 multi-IP) | t4g.small | ~0,0184 |
| Elastic IP (em uso) | 1 | ~0,005 |
| CloudFront+S3 | free tier (1º ano) | ~0 |
| **Total LIGADO** | | **~US$0,042/h ≈ US$1/dia 24h** |

**Cenário realista** (ensaios+demo, ~6h/dia × 4 dias = ~24h): **~US$1 no total**. **Pior caso** (esquecido 1 mês, ou CloudFront fora do free tier após 1 ano + egress): dezenas de dólares. **Guarda-corpos obrigatórios**: AWS Budgets (alerta US$5/US$10) + EventBridge stop às 22h + **`terraform destroy` testado no D2** (atenção a Elastic IP órfão e bucket com versioning, que não somem sozinhos).

### 7.5 Evidência de isolamento que a banca consegue VER

"Monitor não alcança a sala" é uma afirmação de routing table/SG — **inútil se não for demonstrável ao vivo**. Roteiro reproduzível:
- Do **container-monitor** (subnet pública): `curl http://10.3.21.101:80` → **timeout** (sem rota/SG).
- Do **relay** (EC2): `curl` na mesma máquina → **sucesso**.
- Mostrar a **route table** da subnet de sala sem `0.0.0.0/0` e o **SG** que só aceita do relay.

Esse "antes/depois" de dois `curl` é o que transforma "a rede é a estrela" de slide em **prova**.

---

## 8. Integração no Intranet + UX + (sem clonagem)

### 8.1 Estratégia de integração (decisão revista — clone cortado)

`X-Frame-Options: SAMEORIGIN` mata iframe cross-origin. **Decisão final → recriar um `_Layout.cshtml` mínimo à mão** (Bootstrap genérico + logo/cores aproximadas, 1–2h) e construir as views em `Areas/Monitoria/`. **O clone Playwright do intranet foi cortado**: consome 1–2 dias frágeis (MFA interativo, allowlist, sanitização de PII à mão), **não pontua na banca** ("clonou o CSS" não é o produto) e cria **risco LGPD real** (PII de alunos numa máquina de dev + commit). "Parecer nativo" é *nice-to-have*; o produto é o que está atrás da **API REST `/api/monitoria/v1`** — as views Razor são clientes finos, portáveis para a Area nativa real depois. Chat via **SignalR** (fallback long-polling).

### 8.2 Menu

Grupo de 1º nível **"Monitoria"** (visível só ao role Monitor) → **"Salas e Equipamentos"** (M2, herói) + **"Atendimento ao Aluno"** (M1), perto de "Alterar senha". Aluno/professor entra por **QR/deep-link** (`/monitoria/chamado/novo?sala=201`), não pelo menu.

### 8.3 Wireframes-chave (ASCII)

**Dashboard de sala (M2 — tela herói)** — `.100`=professor destacado; tabela PC/IP/estado/CPU/RAM/disco/temp/últ.check/alerta; **comparação histórica** flagando `RAM 16→8 GB = possível ROUBO`, `SEM CHECK há 2h`; ações `[Ligar TODOS (WoL)]` `[Desligar TODOS]` e por-PC; tooltip mostra o caminho seguro `dashboard→back→relay→.100→sala`.

**Fila por andar (monitor, M1)** — prioridade auto por palavra-chave; badge ao entrar chamado do SEU andar; outros andares só-leitura; roteamento exibido `sala 201 → andar 2 → você`; ação `[ASSUMIR]`.

**Chat do monitor (após assumir, M1)** — painel direito de **ações que evitam ir à sala**: `[Desbloquear conta]` `[Resetar senha (aka.ms/sspr)]` `[Ver health do PC]` `[Enviar WoL]`; eventos do sistema entram como mensagens; resolução: remoto / precisa ir à sala / **[Encaminhar ao Suporte]** (botão que marca a flag + evento — **sem integração real** com o "Chamados" legado).

**Chat do aluno (M1)** — mobile-first (abre pelo QR no celular); Nome/Sala/Problema **pré-preenchidos** pela URL; botão "ainda preciso de ajuda presencial".

> O "Chamados" legado **não é integrado** na demo: o escalonamento é um **botão fake** que registra `encaminhado_suporte=true` + evento de auditoria. A ponte real é roadmap.

---

## 9. Estrutura do Repositório (enxuta)

```
hackathon-monitoria/
├── README.md                      # pitch + como rodar a demo + roteiro de 5 min
├── docs/
│   ├── ARQUITETURA.md             # ESTE documento
│   └── threat-model.md            # (opcional; resumo já está aqui em §5)
├── app/                           # solução ASP.NET MVC 5 (.NET Framework)
│   ├── Monitoria.sln
│   ├── src/
│   │   ├── Monitoria.Web/          # app MVC; _Layout recriado à mão (sem clone)
│   │   │   ├── Areas/Monitoria/    # Controllers (Salas, Health, Relay, Atendimento) + Views + Hubs (SignalR)
│   │   │   ├── Auth/               # STUB de auth do monitor p/ a demo (troca por Entra em prod)
│   │   │   └── _theme/             # Bootstrap genérico + logo/cores
│   │   ├── Monitoria.Core/         # domínio, estados, roteamento por andar (FK), diff de inventário
│   │   ├── Monitoria.Data/         # EF/Dapper, migrations Postgres
│   │   └── Monitoria.Relay/        # cliente da fila outbound, HMAC, long-poll mTLS
│   └── tests/                      # unit: roteamento, RBAC, HMAC, diff de inventário
├── agent/                         # scripts zero-install (GPO na realidade)
│   ├── healthcheck.ps1            # coleta CIM + HMAC + POST
│   ├── relay-sala.ps1             # long-poll + Send-WoL + shutdown (roda no .100)
│   └── gpo/                       # startup/scheduled-task templates
├── infra/                        # Terraform
│   ├── main.tf  vpc.tf  salas.tf  # for_each sobre mapa de salas
│   ├── ec2.tf  cloudfront.tf  budgets.tf  schedule-stop.tf
│   └── variables.tf  outputs.tf
├── demo/                         # simulação das salas
│   ├── docker-compose.yml        # containers pwsh (PCs fake) + 2 na mesma bridge p/ WoL L2 real
│   ├── pc-fixtures/              # inventário por "PC" (editável p/ simular furto)
│   └── seed/                     # seed determinístico: 1 andar, 1 sala, 1 monitor, 3 PCs
└── db/
    ├── migrations/               # SQL versionado (schema §3.6)
    └── seed.sql                  # estado inicial garantido + "botão do furto" pré-conectado
```
*(Removidos da versão anterior: `clone-intranet/` inteiro, `dynamodb.tf`, `adr/` por conflito, `Monitoria.Relay` com Ed25519 → agora HMAC. ADRs só se sobrar tempo.)*

---

## 10. Plano de Execução — 1 Semana (D1..D7), 1 dev + IA — REALISTA

Premissas: **1 desenvolvedor + IA** (tokens abundantes aceleram código/boilerplate/scripts, mas **não compram tempo de integração, teste ao vivo nem debug de rede**). **M2 é o herói; M1 é o segundo ato.** Regra-mãe: **demo cedo, demo sempre** — primeiro E2E (feio) no **D4**, não no D7.

| Dia | Foco (realista para 1 dev+IA) | Entregável que prova valor |
|---|---|---|
| **D1** | **Infra mínima que sobe + decisões travadas.** Terraform: VPC + 1 subnet-sala + EC2 relay/back + Postgres-container + seed determinístico (1 andar, 1 sala, 3 PCs). **Stub de auth do monitor.** **`_Layout` recriado à mão** (1–2h, sem clone). **`terraform destroy` testado.** | "A infra sobe, o monitor loga (stub), a rede isola" — visível no console + 2 `curl` (§7.5). |
| **D2** | **Health ponta a ponta + WS hello-world.** `healthcheck.ps1` nos containers pwsh → `POST /health/report` (rede interna, **HMAC→ts→IP**) → snapshot+histórico no Postgres → dashboard. **Testar handshake SignalR através do CloudFront** (de-risk antecipado). | Dashboard mostra PCs reportando; POST sem HMAC → 401; POST de fora → 403; "WS sobe atrás do CDN (ou cai pro fallback testado)". |
| **D3** | **WoL + shutdown + anti-furto (o herói).** Fila outbound (long-poll mTLS) → relay/`.100` → **WoL L2 real entre 2 containers na bridge** + `docker start`/`stop` como orquestração rotulada. Editar fixture (RAM 16→8) dispara `maquina.alerta`. | "Liguei/desliguei a sala pelo painel (protocolo real na bridge) + o painel detectou o furto." |
| **D4** | **Polish de M2 + 1º ENSAIO E2E (feio).** Confirmação dupla/RBAC nas ações em massa, auditoria, evidência de isolamento (§7.5) no roteiro. **Rodar a demo de M2 inteira cronometrada.** | **M2 já é demo vendável e ensaiada.** (Se o tempo travar aqui, há entregável.) |
| **D5** | **M1 começa: chamados + roteamento + assumir.** `POST /tickets` (QR deep-link), fila por andar (FK), assumir atômico, 4 estados + auditoria. Views na Area reusando `_Layout`. | "Chamado da 201 cai só pro monitor do andar 2; ele assume." |
| **D6** | **M1 realtime: chat SignalR** (monitor↔aluno) + ações inline (WoL/health no chat) + botão "Encaminhar ao Suporte" (fake) + `ticket_token` (TTL curto). Fallback long-polling validado. | "Resolvi remoto sem subir à sala" — chat dos dois lados. |
| **D7** | **Ensaio E2E final + buffer.** Roteiro de 5 min, Budgets/stop-schedule, `terraform destroy`/recriar de novo, slides. **CI/CD OIDC só se sobrar.** | Run completo cronometrado (M2 sólido + M1 se entregue) + teardown limpo. |

> **Caminho crítico real** (corrigido): **`infra mínima que sobe → stub de auth → 1 fluxo E2E visível`**, **não** "WoL/shutdown de verdade" (que não existem na AWS). D1→D4 entrega **M2 sólido e ensaiado**; D5→D6 são o **segundo ato** (M1), cortáveis sem matar a demo. **Riscos antecipados**: WS atrás de CloudFront de-riscado no D2 (não D5); 1º ensaio no D4 (não D7); D7 tem buffer real porque o herói já fechou no D4.

---

## 11. Questões em Aberto (confirmar após levantamento / configurar AWS)

1. **Mapa exato sala→sub-rede**: os exemplos do enunciado (201→`10.3.21`, 202→`10.3.22`) divergem da fórmula `10.3.{20+andar}`. Tratado como **tabela de config**; confirmar valores reais.
2. **Versão do Bootstrap/CSS** do intranet (3/4/5? tema custom?) — para aproximar o `_Layout` recriado.
3. **Estrutura/rota do menu** e onde vivem "Alterar senha" e o "Chamados" legado — posicionar "Monitoria" e validar a colisão de nome.
4. **Como o role/perfil é exposto** (claim Entra? campo do usuário?) — em prod, troca o stub de auth pelo Entra; gate do menu "Monitoria".
5. **SignalR/WebSocket** já em uso em alguma tela do intranet? Senão, confirmar fallback long-polling (e a config de CloudFront p/ WS).
6. **WinRM padronizado por GPO?** — habilita a variante de shutdown via `Stop-Computer`.
7. **Switches suportam directed-broadcast?** — habilita o fallback de WoL sem depender do `.100`.
8. **`.100` do professor pode ser oficializado como relay-da-sala?** (decisão organizacional, não técnica — é o nó de onde o WoL realmente nasce).
9. **Netblock(s) FIAP canônicos** para a `allowlist_rede` (além de `10.3.0.0/16`).
10. **Nome final do M1**: "Atendimento ao Aluno" (recomendado) vs "Chamados de Sala" — validar com a banca.
11. **AWS**: região (sa-east-1 assumida), limites da conta de estudante (vCPU quota, Elastic IP, se permite OIDC IAM provider caso o CI/CD volte ao escopo).
12. **GPO/imagem**: viabilidade de Fast Startup OFF + WoL na BIOS em todo o parque (pré-requisito do WoL real).
13. **Fluxo de IP do health**: confirmar **antes do D2** que o POST de health **não** atravessa CloudFront (senão `sourceIP` vira o do CDN e a checagem de §5.5 quebra) — validado na demo via ingress interno, mas precisa do desenho de rede real em prod.
14. **Taxa de falso-positivo do anti-furto** em hardware OEM real (seriais WMI vazios/genéricos) e desenho do "modo manutenção" + aprovação humana antes de re-baseline.

---

## Decisões e Cortes

Esta versão foi **deliberadamente desinflada** após revisão adversarial. O critério único: *tudo que não couber num demo E2E na AWS, para **1 dev + IA em 7 dias**, é peso morto*. Abaixo, o que foi cortado/simplificado e **por quê** — e para onde foi (roadmap vs. lixo).

### Escopo
- **M2 eleito herói, M1 como 2º ato (decidido no D1).** *Por quê*: dois módulos completos eram ~2–3× o cabível; comprometer-se cedo evita descobrir no D7 que nada fechou. M2 é mais visual, diferenciado e menos dependente de telas pixel-perfect. M1 é cortável sem matar a demo.

### Cortado de vez (vira roadmap, não código)
- **DynamoDB (telemetria) → tabela Postgres `health_snapshot` + índice.** O volume justificador (centenas de PCs) **não existe na demo** (~5–10 containers). Dois data-paths = dobro de código/IAM/bugs. Reintroduzível na escala real.
- **Clone Playwright do intranet → `_Layout` recriado à mão (1–2h).** Consumia 1–2 dias frágeis, **não pontua** na banca, e criava **risco LGPD** (PII de alunos + commit). Maior corte de risco do projeto.
- **`EXCLUDE USING gist` + `btree_gist` + vigência temporal de plantão → FK `andar.monitor_atual_id`.** Ninguém testa overlap de plantões em 7 dias; troca de plantão é um `UPDATE`.
- **Ed25519 + mTLS bidirecional → HMAC compartilhado.** Era um capítulo de cripto; mTLS entre back e relay no mesmo EC2 é teatro. **A assimétrica fica como recomendação de prod no threat model**, onde vende.
- **HMAC por-máquina via HKDF + rotação de 2 segredos → 1 segredo compartilhado.** Roadmap.
- **Hash encadeado da auditoria → tabela append-only simples.** SIEM/hash-chain é prod.
- **Escalonamento real com o "Chamados" legado → botão fake** (`encaminhado_suporte=true` + evento). Integração com outro time é fora de escopo.
- **CI/CD GitHub Actions + OIDC + SSM RunCommand + plan-no-PR → `terraform apply` + deploy manual** (OIDC só "se sobrar no D7"). Não gastar um dia em trust policy de IAM.

### Simplificado (mantido, porém menor)
- **Máquina de estados do chamado: 6 → 4 estados**, validação na camada de serviço (não `CHECK` elaborados). A de `comando_maquina` **foi mantida** — é o coração do módulo herói.
- **IDs ULID → `bigint` simples**; **cursor pagination + envelope de erro rico → paginação trivial + envelope mínimo.** Adiados.
- **Estrutura de repo: 6+ dirs e ADR-por-conflito → estrutura enxuta**; ADRs só se sobrar.
- **Tipos Postgres `CIDR/INET/MACADDR/CITEXT` mantidos** — são nativos, custo zero, e tornam a validação de rede trivial (não eram o over-engineering; o `EXCLUDE GiST` era).

### Furos técnicos corrigidos (não eram excesso — eram erros)
- **WoL "sai de dentro da sala" pelo `.100`** (§6.3): o magic packet é L2 e não roteia; ele **nasce no PC do professor**, que recebe a ordem por long-poll de saída. Na demo, **L2 real provado entre 2 containers na mesma bridge Docker**, separado e rotulado da orquestração `docker start` entre salas — para **não afirmar que `docker start` é WoL**.
- **Shutdown "sem agente" explicado com honestidade** (§6.4): há, sim, um **script PowerShell persistente** (Scheduled Task/SYSTEM) — "sem instalação", não "sem agente". O PC **puxa** o comando na própria conexão de saída e roda `shutdown.exe` local; **sem WinRM/DCOM/porta de entrada**. Na demo vira `docker stop` (rotulado), mas o **caminho de controle é idêntico ao de prod**.
- **Validação de health reforçada além do IP** (§5.5): ordem **HMAC (peso) → ts/nonce → IP (complementar) → rate-limit → schema**. IP é cosmético (spoofável intra-VPC); o HMAC sobre raw body carrega a integridade. **Pegadinha de ingress corrigida**: health **não passa por CloudFront** (senão `sourceIP` vira o do CDN) — entra direto na EC2 pela rede interna; o diagrama agora mostra **dois ingress** explícitos.
- **`/machines/{ip}` → `/machines/{maquina_id}` (UUID)**: IP é frágil como identidade (DHCP/reuso/spoof).
- **`ticket_token` mitigado**: TTL curto + expira ao resolver + rate-limit por sala (anti-spam de QR).

### Riscos de cronograma neutralizados
- **WebSocket atrás de CloudFront de-riscado no D2** (hello-world), não no D5 — é o item de maior risco ao vivo; **fallback long-polling é requisito, com modo "demo local" sem CDN** como rede de segurança.
- **1º ensaio E2E no D4** (mesmo feio), não no D7 — "demo cedo, demo sempre".
- **`terraform destroy` testado no D2** (Elastic IP órfão / bucket versionado não somem sozinhos), não no D7.
- **Caminho crítico recolocado**: `infra que sobe → stub de auth → 1 fluxo E2E visível` — **não** tentar tornar WoL/shutdown "reais" na AWS (não são); gastar o tempo no que é demonstrável.