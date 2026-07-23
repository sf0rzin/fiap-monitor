-- Deterministic demo seed with one floor, one room, one relay, and four computers.
-- Includes the expected inventory baseline used by the theft-detection scenario.

-- ---------- Users with stable UUIDs ----------
INSERT INTO usuario (id, email, nome, ra) VALUES
  ('00000000-0000-0000-0000-000000000001', 'monitor.floor2@fiap.com.br', 'Floor 2 Monitor', NULL),
  ('00000000-0000-0000-0000-000000000002', 'coordinator@fiap.com.br',    'Monitoring Coordinator', NULL),
  ('00000000-0000-0000-0000-000000000003', 'student.demo@fiap.com.br',   'Demo Student', 'RM550000');

INSERT INTO usuario_papel (usuario_id, papel) VALUES
  ('00000000-0000-0000-0000-000000000001', 'monitor'),
  ('00000000-0000-0000-0000-000000000002', 'monitor'),
  ('00000000-0000-0000-0000-000000000002', 'coordenador'),
  ('00000000-0000-0000-0000-000000000003', 'aluno');

-- ---------- Campus structure: floor 2 and room 201 ----------
INSERT INTO andar (id, numero, monitor_atual_id) VALUES
  (2, 2, '00000000-0000-0000-0000-000000000001');

INSERT INTO sala (id, numero, andar_id, netblock_cidr, ip_professor) VALUES
  (201, 201, 2, '10.3.21.0/24', '10.3.21.100');

-- ---------- Relay and room assignment ----------
INSERT INTO servidor_relay (id, nome, online, ultimo_ping) VALUES
  ('00000000-0000-0000-0000-0000000000aa', 'relay-demo', TRUE, now());
INSERT INTO relay_sala (relay_id, sala_id) VALUES
  ('00000000-0000-0000-0000-0000000000aa', 201);

-- ---------- Computers: teacher .100 and students .101/.102/.103 ----------
-- Deterministic locally administered MAC addresses encode the matching IP suffix.
INSERT INTO maquina (id, sala_id, numero_na_sala, papel, hostname, ip, mac, patrimonio) VALUES
  ('00000000-0000-0000-0000-000000000100', 201, 100, 'professor', 'PROF-201',   '10.3.21.100', '02:00:0a:03:15:64', 'PAT-201-100'),
  ('00000000-0000-0000-0000-000000000101', 201, 101, 'aluno',     'ALN-201-01', '10.3.21.101', '02:00:0a:03:15:65', 'PAT-201-101'),
  ('00000000-0000-0000-0000-000000000102', 201, 102, 'aluno',     'ALN-201-02', '10.3.21.102', '02:00:0a:03:15:66', 'PAT-201-102'),
  ('00000000-0000-0000-0000-000000000103', 201, 103, 'aluno',     'ALN-201-03', '10.3.21.103', '02:00:0a:03:15:67', 'PAT-201-103');

-- ---------- Initial health keeps the dashboard populated until live reports arrive ----------
INSERT INTO health_snapshot_atual (maquina_id, coletado_em, online, cpu_pct, mem_pct, disco_livre_gb, temp_cpu_c, uptime_seg, usuario_logado, componentes_ok, alerta) VALUES
  ('00000000-0000-0000-0000-000000000100', now(), TRUE,  12, 38, 210, 45, 7200, 'PROF\\professor', TRUE,  NULL),
  ('00000000-0000-0000-0000-000000000101', now(), TRUE,  23, 51, 180, 52, 3600, 'aluno',          TRUE,  NULL),
  ('00000000-0000-0000-0000-000000000102', now(), TRUE,  8,  29, 230, 41, 5400, NULL,             TRUE,  NULL),
  ('00000000-0000-0000-0000-000000000103', now(), FALSE, NULL, NULL, NULL, NULL, NULL, NULL,       NULL,  NULL);

-- ---------- Expected inventory; the theft demo removes RAM-8GB-SN-BBB222 from .101 ----------
INSERT INTO inventario_componente (maquina_id, tipo, identificador, esperado, presente, detectado_em) VALUES
  ('00000000-0000-0000-0000-000000000101', 'ram',   'RAM-8GB-SN-AAA111', TRUE, TRUE, now()),
  ('00000000-0000-0000-0000-000000000101', 'ram',   'RAM-8GB-SN-BBB222', TRUE, TRUE, now()),
  ('00000000-0000-0000-0000-000000000101', 'disco', 'SSD-256-SN-CCC333', TRUE, TRUE, now()),
  ('00000000-0000-0000-0000-000000000101', 'gpu',   'IGPU-INTEL-UHD',    TRUE, TRUE, now());

-- ---------- Support categories ----------
INSERT INTO categoria_problema (nome, prioridade_padrao, resolve_remoto) VALUES
  ('Forgotten password',         'alta',  TRUE),
  ('Account locked',             'alta',  TRUE),
  ('Computer will not turn on',  'media', TRUE),
  ('No internet access',         'media', TRUE),
  ('Air conditioning',           'baixa', TRUE),
  ('Projector / TV',             'media', FALSE),
  ('Peripheral device',          'baixa', FALSE),
  ('Other',                      'media', TRUE);

-- ---------- Network allowlist for health-report validation ----------
INSERT INTO allowlist_rede (cidr, descricao) VALUES
  ('10.3.0.0/16', 'FIAP labs (isolated network)'),
  ('10.0.0.0/16', 'Infrastructure VPC (AWS demo)');

-- ---------- Example request ----------
INSERT INTO chamado (codigo, solicitante_id, solicitante_nome, sala_id, categoria_id, titulo, descricao, prioridade, status)
VALUES (
  'CHM-DEMO-0001',
  '00000000-0000-0000-0000-000000000003',
  'Demo Student',
  201,
  (SELECT id FROM categoria_problema WHERE nome = 'Forgotten password'),
  'Forgotten password',
  'I cannot sign in to the computer in room 201.',
  'alta',
  'aberto'
);
INSERT INTO conversa (chamado_id) VALUES ((SELECT id FROM chamado WHERE codigo = 'CHM-DEMO-0001'));
INSERT INTO chamado_evento (chamado_id, tipo, ator_id, ator_nome)
VALUES ((SELECT id FROM chamado WHERE codigo = 'CHM-DEMO-0001'), 'aberto',
        '00000000-0000-0000-0000-000000000003', 'Demo Student');
