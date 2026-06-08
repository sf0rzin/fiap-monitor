-- 0001_init.sql — Schema do Painel da Monitoria (FIAP). Postgres 14+.
-- Ver docs/ARQUITETURA.md §3. Tipos de rede nativos (CIDR/INET/MACADDR) sustentam a validação.

CREATE EXTENSION IF NOT EXISTS pgcrypto;  -- gen_random_uuid()
CREATE EXTENSION IF NOT EXISTS citext;    -- e-mail case-insensitive

-- ===================== ENUMs =====================
CREATE TYPE chamado_status_enum AS ENUM ('aberto', 'em_atendimento', 'resolvido', 'cancelado');
CREATE TYPE comando_status_enum AS ENUM ('enfileirado', 'enviado', 'executado', 'falhou', 'timeout', 'rejeitado');
CREATE TYPE comando_tipo_enum   AS ENUM ('wol', 'shutdown', 'reboot', 'health_on_demand');

-- ===================== Pessoas / RBAC =====================
CREATE TABLE usuario (
  id        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  entra_oid TEXT UNIQUE,
  email     CITEXT UNIQUE NOT NULL,
  nome      TEXT NOT NULL,
  ra        TEXT,
  ativo     BOOLEAN NOT NULL DEFAULT TRUE,
  criado_em TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE usuario_papel (
  usuario_id UUID NOT NULL REFERENCES usuario(id) ON DELETE CASCADE,
  papel      TEXT NOT NULL CHECK (papel IN ('aluno', 'professor', 'monitor', 'coordenador', 'admin_suporte')),
  PRIMARY KEY (usuario_id, papel)
);

-- ===================== Estrutura física =====================
CREATE TABLE andar (
  id               SMALLINT PRIMARY KEY,
  numero           SMALLINT UNIQUE NOT NULL,
  predio           TEXT NOT NULL DEFAULT 'principal',
  monitor_atual_id UUID REFERENCES usuario(id)   -- roteamento por andar: FK simples (sem vigência temporal)
);

CREATE TABLE sala (
  id            INT PRIMARY KEY,
  numero        INT UNIQUE NOT NULL,
  andar_id      SMALLINT NOT NULL REFERENCES andar(id),
  netblock_cidr CIDR NOT NULL UNIQUE,            -- IP é tabela, não fórmula
  ip_professor  INET NOT NULL
);

-- ===================== M1 — Atendimento ao Aluno =====================
CREATE TABLE categoria_problema (
  id                SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  nome              TEXT UNIQUE NOT NULL,
  prioridade_padrao TEXT NOT NULL DEFAULT 'media',
  resolve_remoto    BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE chamado (
  id                  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  codigo              TEXT UNIQUE NOT NULL,
  solicitante_id      UUID REFERENCES usuario(id),
  solicitante_nome    TEXT NOT NULL,
  sala_id             INT NOT NULL REFERENCES sala(id),
  categoria_id        SMALLINT REFERENCES categoria_problema(id),
  titulo              TEXT NOT NULL,
  descricao           TEXT,
  prioridade          TEXT NOT NULL DEFAULT 'media',
  status              chamado_status_enum NOT NULL DEFAULT 'aberto',
  monitor_assumiu_id  UUID REFERENCES usuario(id),
  encaminhado_suporte BOOLEAN NOT NULL DEFAULT FALSE,
  origem              TEXT NOT NULL DEFAULT 'web',
  aberto_em           TIMESTAMPTZ NOT NULL DEFAULT now(),
  assumido_em         TIMESTAMPTZ,
  resolvido_em        TIMESTAMPTZ
);
CREATE INDEX idx_chamado_fila ON chamado (status, prioridade, aberto_em);
CREATE INDEX idx_chamado_sala ON chamado (sala_id);

CREATE TABLE chamado_evento (
  id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  chamado_id BIGINT NOT NULL REFERENCES chamado(id) ON DELETE CASCADE,
  tipo       TEXT NOT NULL,            -- aberto | assumido | mensagem | resolvido | encaminhado | cancelado
  ator_id    UUID REFERENCES usuario(id),
  ator_nome  TEXT,
  detalhe    JSONB,
  ts         TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_chamado_evento ON chamado_evento (chamado_id, ts);

CREATE TABLE conversa (
  id           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  chamado_id   BIGINT UNIQUE NOT NULL REFERENCES chamado(id) ON DELETE CASCADE,
  aberta_em    TIMESTAMPTZ NOT NULL DEFAULT now(),
  encerrada_em TIMESTAMPTZ
);

CREATE TABLE mensagem_chat (
  id            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  conversa_id   BIGINT NOT NULL REFERENCES conversa(id) ON DELETE CASCADE,
  autor_id      UUID REFERENCES usuario(id),
  autor_nome    TEXT NOT NULL,
  autor_papel   TEXT,
  corpo         TEXT NOT NULL,
  client_msg_id TEXT,                  -- idempotência do envio
  enviada_em    TIMESTAMPTZ NOT NULL DEFAULT now(),
  lida_em       TIMESTAMPTZ
);
CREATE INDEX idx_mensagem_conversa ON mensagem_chat (conversa_id, enviada_em);
CREATE UNIQUE INDEX idx_mensagem_dedupe ON mensagem_chat (conversa_id, client_msg_id) WHERE client_msg_id IS NOT NULL;

-- ===================== M2 — Salas e Equipamentos =====================
CREATE TABLE servidor_relay (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  nome        TEXT NOT NULL,
  online      BOOLEAN NOT NULL DEFAULT FALSE,
  ultimo_ping TIMESTAMPTZ
);

CREATE TABLE relay_sala (
  relay_id UUID NOT NULL REFERENCES servidor_relay(id) ON DELETE CASCADE,
  sala_id  INT NOT NULL REFERENCES sala(id) ON DELETE CASCADE,
  PRIMARY KEY (relay_id, sala_id)
);

CREATE TABLE maquina (
  id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  sala_id        INT NOT NULL REFERENCES sala(id),
  numero_na_sala SMALLINT NOT NULL,
  papel          TEXT NOT NULL DEFAULT 'aluno',   -- 'professor' | 'aluno'
  hostname       TEXT,
  ip             INET NOT NULL UNIQUE,
  mac            MACADDR NOT NULL UNIQUE,
  patrimonio     TEXT,
  ativa          BOOLEAN NOT NULL DEFAULT TRUE,
  UNIQUE (sala_id, numero_na_sala)
);

CREATE TABLE health_snapshot_atual (
  id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  maquina_id     UUID UNIQUE NOT NULL REFERENCES maquina(id) ON DELETE CASCADE,
  coletado_em    TIMESTAMPTZ NOT NULL,
  online         BOOLEAN NOT NULL,
  cpu_pct        REAL,
  mem_pct        REAL,
  disco_livre_gb REAL,
  temp_cpu_c     REAL,
  uptime_seg     BIGINT,
  usuario_logado TEXT,
  componentes_ok BOOLEAN,
  alerta         TEXT
);

CREATE TABLE health_snapshot (
  id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  maquina_id     UUID NOT NULL REFERENCES maquina(id) ON DELETE CASCADE,
  coletado_em    TIMESTAMPTZ NOT NULL,
  online         BOOLEAN NOT NULL,
  cpu_pct        REAL,
  mem_pct        REAL,
  disco_livre_gb REAL,
  temp_cpu_c     REAL,
  uptime_seg     BIGINT,
  payload        JSONB
);
CREATE INDEX idx_health_hist ON health_snapshot (maquina_id, coletado_em DESC);

CREATE TABLE inventario_componente (
  id            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  maquina_id    UUID NOT NULL REFERENCES maquina(id) ON DELETE CASCADE,
  tipo          TEXT NOT NULL,             -- 'ram' | 'disco' | 'gpu' | 'cpu'
  identificador TEXT,                      -- serial/part
  esperado      BOOLEAN NOT NULL DEFAULT TRUE,
  presente      BOOLEAN,
  detectado_em  TIMESTAMPTZ,
  UNIQUE (maquina_id, tipo, identificador)
);

CREATE TABLE comando_maquina (
  id                BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  maquina_id        UUID REFERENCES maquina(id),
  sala_id           INT REFERENCES sala(id),
  tipo              comando_tipo_enum NOT NULL,
  status            comando_status_enum NOT NULL DEFAULT 'enfileirado',
  solicitante_id    UUID NOT NULL REFERENCES usuario(id),
  servidor_relay_id UUID REFERENCES servidor_relay(id),
  payload           JSONB,
  resultado         JSONB,
  erro_msg          TEXT,
  nonce             TEXT,
  criado_em         TIMESTAMPTZ NOT NULL DEFAULT now(),
  enviado_em        TIMESTAMPTZ,
  finalizado_em     TIMESTAMPTZ,
  deadline_at       TIMESTAMPTZ,
  CONSTRAINT chk_alvo CHECK (maquina_id IS NOT NULL OR sala_id IS NOT NULL)
);
CREATE INDEX idx_comando_pendente ON comando_maquina (status, criado_em) WHERE status IN ('enfileirado', 'enviado');

-- ===================== Transversal =====================
CREATE TABLE allowlist_rede (
  id        SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  cidr      CIDR UNIQUE NOT NULL,
  descricao TEXT,
  ativo     BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE auditoria (
  id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  ts         TIMESTAMPTZ NOT NULL DEFAULT now(),
  ator       TEXT,
  acao       TEXT NOT NULL,
  sala_id    INT,
  alvo_ip    INET,
  decisao    TEXT NOT NULL,             -- 'permitido' | 'negado'
  motivo     TEXT,
  comando_id BIGINT,
  resultado  TEXT,
  ip_origem  INET,
  request_id TEXT
);
