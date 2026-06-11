-- 0001_init.sql (SQL Server / T-SQL) — Schema do Painel da Monitoria (FIAP).
-- Porte do schema Postgres (db/migrations/0001_init.sql). Aplicado em base nova.
-- Tipos de rede como NVARCHAR; enums como CHECK; UUID via UNIQUEIDENTIFIER/NEWID().

-- Filtered indexes (WHERE) exigem estas opções de sessão ligadas.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- ===================== Pessoas =====================
CREATE TABLE usuario (
  id        UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
  entra_oid NVARCHAR(128) NULL,   -- sem UNIQUE: SQL Server só permite 1 NULL em coluna UNIQUE
  email     NVARCHAR(256) NOT NULL UNIQUE,
  nome      NVARCHAR(256) NOT NULL,
  ra        NVARCHAR(64) NULL,
  ativo     BIT NOT NULL DEFAULT 1,
  criado_em DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME()
);

CREATE TABLE usuario_papel (
  usuario_id UNIQUEIDENTIFIER NOT NULL REFERENCES usuario(id) ON DELETE CASCADE,
  papel      NVARCHAR(32) NOT NULL CHECK (papel IN ('aluno','professor','monitor','coordenador','admin_suporte')),
  CONSTRAINT pk_usuario_papel PRIMARY KEY (usuario_id, papel)
);

-- ===================== Estrutura física =====================
CREATE TABLE andar (
  id               SMALLINT NOT NULL PRIMARY KEY,
  numero           SMALLINT NOT NULL UNIQUE,
  predio           NVARCHAR(64) NOT NULL DEFAULT 'principal',
  monitor_atual_id UNIQUEIDENTIFIER NULL REFERENCES usuario(id)
);

CREATE TABLE sala (
  id            INT NOT NULL PRIMARY KEY,
  numero        INT NOT NULL UNIQUE,
  andar_id      SMALLINT NOT NULL REFERENCES andar(id),
  netblock_cidr NVARCHAR(64) NOT NULL UNIQUE,
  ip_professor  NVARCHAR(45) NOT NULL
);

-- ===================== M1 — Atendimento ao Aluno =====================
CREATE TABLE categoria_problema (
  id                SMALLINT IDENTITY(1,1) PRIMARY KEY,
  nome              NVARCHAR(128) NOT NULL UNIQUE,
  prioridade_padrao NVARCHAR(16) NOT NULL DEFAULT 'media',
  resolve_remoto    BIT NOT NULL DEFAULT 1
);

CREATE TABLE chamado (
  id                  BIGINT IDENTITY(1,1) PRIMARY KEY,
  codigo              NVARCHAR(64) NOT NULL UNIQUE,
  solicitante_id      UNIQUEIDENTIFIER NULL REFERENCES usuario(id),
  solicitante_nome    NVARCHAR(256) NOT NULL,
  sala_id             INT NOT NULL REFERENCES sala(id),
  categoria_id        SMALLINT NULL REFERENCES categoria_problema(id),
  titulo              NVARCHAR(256) NOT NULL,
  descricao           NVARCHAR(MAX) NULL,
  prioridade          NVARCHAR(16) NOT NULL DEFAULT 'media',
  status              NVARCHAR(20) NOT NULL DEFAULT 'aberto'
                       CHECK (status IN ('aberto','em_atendimento','resolvido','cancelado')),
  monitor_assumiu_id  UNIQUEIDENTIFIER NULL REFERENCES usuario(id),
  encaminhado_suporte BIT NOT NULL DEFAULT 0,
  origem              NVARCHAR(32) NOT NULL DEFAULT 'web',
  aberto_em           DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
  assumido_em         DATETIME2(3) NULL,
  resolvido_em        DATETIME2(3) NULL
);
CREATE INDEX idx_chamado_fila ON chamado (status, prioridade, aberto_em);
CREATE INDEX idx_chamado_sala ON chamado (sala_id);

CREATE TABLE chamado_evento (
  id         BIGINT IDENTITY(1,1) PRIMARY KEY,
  chamado_id BIGINT NOT NULL REFERENCES chamado(id) ON DELETE CASCADE,
  tipo       NVARCHAR(32) NOT NULL,
  ator_id    UNIQUEIDENTIFIER NULL REFERENCES usuario(id),
  ator_nome  NVARCHAR(256) NULL,
  detalhe    NVARCHAR(MAX) NULL,
  ts         DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME()
);
CREATE INDEX idx_chamado_evento ON chamado_evento (chamado_id, ts);

CREATE TABLE conversa (
  id           BIGINT IDENTITY(1,1) PRIMARY KEY,
  chamado_id   BIGINT NOT NULL UNIQUE REFERENCES chamado(id) ON DELETE CASCADE,
  aberta_em    DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
  encerrada_em DATETIME2(3) NULL
);

CREATE TABLE mensagem_chat (
  id            BIGINT IDENTITY(1,1) PRIMARY KEY,
  conversa_id   BIGINT NOT NULL REFERENCES conversa(id) ON DELETE CASCADE,
  autor_id      UNIQUEIDENTIFIER NULL REFERENCES usuario(id),
  autor_nome    NVARCHAR(256) NOT NULL,
  autor_papel   NVARCHAR(32) NULL,
  corpo         NVARCHAR(MAX) NOT NULL,
  client_msg_id NVARCHAR(64) NULL,
  enviada_em    DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
  lida_em       DATETIME2(3) NULL
);
CREATE INDEX idx_mensagem_conversa ON mensagem_chat (conversa_id, enviada_em);
CREATE UNIQUE INDEX idx_mensagem_dedupe ON mensagem_chat (conversa_id, client_msg_id)
  WHERE client_msg_id IS NOT NULL;

-- ===================== M2 — Salas e Equipamentos =====================
CREATE TABLE servidor_relay (
  id          UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
  nome        NVARCHAR(128) NOT NULL,
  online      BIT NOT NULL DEFAULT 0,
  ultimo_ping DATETIME2(3) NULL
);

-- sem ON DELETE CASCADE (SQL Server proíbe múltiplos caminhos de cascata p/ a mesma tabela)
CREATE TABLE relay_sala (
  relay_id UNIQUEIDENTIFIER NOT NULL REFERENCES servidor_relay(id),
  sala_id  INT NOT NULL REFERENCES sala(id),
  CONSTRAINT pk_relay_sala PRIMARY KEY (relay_id, sala_id)
);

CREATE TABLE maquina (
  id             UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
  sala_id        INT NOT NULL REFERENCES sala(id),
  numero_na_sala SMALLINT NOT NULL,
  papel          NVARCHAR(16) NOT NULL DEFAULT 'aluno',
  hostname       NVARCHAR(128) NULL,
  ip             NVARCHAR(45) NOT NULL UNIQUE,
  mac            NVARCHAR(32) NOT NULL UNIQUE,
  patrimonio     NVARCHAR(64) NULL,
  ativa          BIT NOT NULL DEFAULT 1,
  CONSTRAINT uq_maquina_sala_num UNIQUE (sala_id, numero_na_sala)
);

CREATE TABLE health_snapshot_atual (
  id             BIGINT IDENTITY(1,1) PRIMARY KEY,
  maquina_id     UNIQUEIDENTIFIER NOT NULL UNIQUE REFERENCES maquina(id) ON DELETE CASCADE,
  coletado_em    DATETIME2(3) NOT NULL,
  online         BIT NOT NULL,
  cpu_pct        REAL NULL,
  mem_pct        REAL NULL,
  disco_livre_gb REAL NULL,
  temp_cpu_c     REAL NULL,
  uptime_seg     BIGINT NULL,
  usuario_logado NVARCHAR(256) NULL,
  componentes_ok BIT NULL,
  alerta         NVARCHAR(MAX) NULL
);

CREATE TABLE health_snapshot (
  id             BIGINT IDENTITY(1,1) PRIMARY KEY,
  maquina_id     UNIQUEIDENTIFIER NOT NULL REFERENCES maquina(id) ON DELETE CASCADE,
  coletado_em    DATETIME2(3) NOT NULL,
  online         BIT NOT NULL,
  cpu_pct        REAL NULL,
  mem_pct        REAL NULL,
  disco_livre_gb REAL NULL,
  temp_cpu_c     REAL NULL,
  uptime_seg     BIGINT NULL,
  payload        NVARCHAR(MAX) NULL
);
CREATE INDEX idx_health_hist ON health_snapshot (maquina_id, coletado_em DESC);

CREATE TABLE inventario_componente (
  id            BIGINT IDENTITY(1,1) PRIMARY KEY,
  maquina_id    UNIQUEIDENTIFIER NOT NULL REFERENCES maquina(id) ON DELETE CASCADE,
  tipo          NVARCHAR(32) NOT NULL,
  identificador NVARCHAR(128) NULL,
  esperado      BIT NOT NULL DEFAULT 1,
  presente      BIT NULL,
  detectado_em  DATETIME2(3) NULL,
  CONSTRAINT uq_inventario UNIQUE (maquina_id, tipo, identificador)
);

CREATE TABLE comando_maquina (
  id                BIGINT IDENTITY(1,1) PRIMARY KEY,
  maquina_id        UNIQUEIDENTIFIER NULL REFERENCES maquina(id),
  sala_id           INT NULL REFERENCES sala(id),
  tipo              NVARCHAR(20) NOT NULL CHECK (tipo IN ('wol','shutdown','reboot','health_on_demand')),
  status            NVARCHAR(20) NOT NULL DEFAULT 'enfileirado'
                     CHECK (status IN ('enfileirado','enviado','executado','falhou','timeout','rejeitado')),
  solicitante_id    UNIQUEIDENTIFIER NOT NULL REFERENCES usuario(id),
  servidor_relay_id UNIQUEIDENTIFIER NULL REFERENCES servidor_relay(id),
  payload           NVARCHAR(MAX) NULL,
  resultado         NVARCHAR(MAX) NULL,
  erro_msg          NVARCHAR(MAX) NULL,
  nonce             NVARCHAR(64) NULL,
  criado_em         DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
  enviado_em        DATETIME2(3) NULL,
  finalizado_em     DATETIME2(3) NULL,
  deadline_at       DATETIME2(3) NULL,
  CONSTRAINT chk_alvo CHECK (maquina_id IS NOT NULL OR sala_id IS NOT NULL)
);
CREATE INDEX idx_comando_pendente ON comando_maquina (status, criado_em)
  WHERE status IN ('enfileirado','enviado');

-- ===================== Transversal =====================
CREATE TABLE allowlist_rede (
  id        SMALLINT IDENTITY(1,1) PRIMARY KEY,
  cidr      NVARCHAR(64) NOT NULL UNIQUE,
  prefixo   NVARCHAR(32) NOT NULL,   -- prefixo p/ match de IP (substitui o operador >>= do Postgres)
  descricao NVARCHAR(256) NULL,
  ativo     BIT NOT NULL DEFAULT 1
);

CREATE TABLE auditoria (
  id         BIGINT IDENTITY(1,1) PRIMARY KEY,
  ts         DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
  ator       NVARCHAR(256) NULL,
  acao       NVARCHAR(64) NOT NULL,
  sala_id    INT NULL,
  alvo_ip    NVARCHAR(45) NULL,
  decisao    NVARCHAR(20) NOT NULL,
  motivo     NVARCHAR(MAX) NULL,
  comando_id BIGINT NULL,
  resultado  NVARCHAR(MAX) NULL,
  ip_origem  NVARCHAR(45) NULL,
  request_id NVARCHAR(64) NULL
);
