-- Deterministic SQL Server seed ported from the PostgreSQL prototype.

INSERT INTO usuario (id, email, nome, ra) VALUES
  ('00000000-0000-0000-0000-000000000001', 'monitor.floor2@fiap.com.br', 'Floor 2 Monitor', NULL),
  ('00000000-0000-0000-0000-000000000002', 'coordinator@fiap.com.br',    'Monitoring Coordinator', NULL),
  ('00000000-0000-0000-0000-000000000003', 'student.demo@fiap.com.br',   'Demo Student', 'RM550000');

INSERT INTO usuario_papel (usuario_id, papel) VALUES
  ('00000000-0000-0000-0000-000000000001', 'monitor'),
  ('00000000-0000-0000-0000-000000000002', 'monitor'),
  ('00000000-0000-0000-0000-000000000002', 'coordenador'),
  ('00000000-0000-0000-0000-000000000003', 'aluno');

INSERT INTO andar (id, numero, monitor_atual_id) VALUES
  (2, 2, '00000000-0000-0000-0000-000000000001');

INSERT INTO sala (id, numero, andar_id, netblock_cidr, ip_professor) VALUES
  (201, 201, 2, '10.3.21.0/24', '10.3.21.100');

INSERT INTO servidor_relay (id, nome, online, ultimo_ping) VALUES
  ('00000000-0000-0000-0000-0000000000aa', 'relay-demo', 1, SYSUTCDATETIME());
INSERT INTO relay_sala (relay_id, sala_id) VALUES
  ('00000000-0000-0000-0000-0000000000aa', 201);

INSERT INTO maquina (id, sala_id, numero_na_sala, papel, hostname, ip, mac, patrimonio) VALUES
  ('00000000-0000-0000-0000-000000000100', 201, 100, 'professor', 'PROF-201',   '10.3.21.100', '02:00:0a:03:15:64', 'PAT-201-100'),
  ('00000000-0000-0000-0000-000000000101', 201, 101, 'aluno',     'ALN-201-01', '10.3.21.101', '02:00:0a:03:15:65', 'PAT-201-101'),
  ('00000000-0000-0000-0000-000000000102', 201, 102, 'aluno',     'ALN-201-02', '10.3.21.102', '02:00:0a:03:15:66', 'PAT-201-102'),
  ('00000000-0000-0000-0000-000000000103', 201, 103, 'aluno',     'ALN-201-03', '10.3.21.103', '02:00:0a:03:15:67', 'PAT-201-103');

INSERT INTO health_snapshot_atual (maquina_id, coletado_em, online, cpu_pct, mem_pct, disco_livre_gb, temp_cpu_c, uptime_seg, usuario_logado, componentes_ok, alerta) VALUES
  ('00000000-0000-0000-0000-000000000100', SYSUTCDATETIME(), 1, 12, 38, 210, 45, 7200, 'PROF\professor', 1, NULL),
  ('00000000-0000-0000-0000-000000000101', SYSUTCDATETIME(), 1, 23, 51, 180, 52, 3600, 'aluno',          1, NULL),
  ('00000000-0000-0000-0000-000000000102', SYSUTCDATETIME(), 1,  8, 29, 230, 41, 5400, NULL,             1, NULL),
  ('00000000-0000-0000-0000-000000000103', SYSUTCDATETIME(), 0, NULL, NULL, NULL, NULL, NULL, NULL,    NULL, NULL);

INSERT INTO inventario_componente (maquina_id, tipo, identificador, esperado, presente, detectado_em) VALUES
  ('00000000-0000-0000-0000-000000000101', 'ram',   'RAM-8GB-SN-AAA111', 1, 1, SYSUTCDATETIME()),
  ('00000000-0000-0000-0000-000000000101', 'ram',   'RAM-8GB-SN-BBB222', 1, 1, SYSUTCDATETIME()),
  ('00000000-0000-0000-0000-000000000101', 'disco', 'SSD-256-SN-CCC333', 1, 1, SYSUTCDATETIME()),
  ('00000000-0000-0000-0000-000000000101', 'gpu',   'IGPU-INTEL-UHD',    1, 1, SYSUTCDATETIME());

INSERT INTO categoria_problema (nome, prioridade_padrao, resolve_remoto) VALUES
  ('Forgotten password',         'alta',  1),
  ('Account locked',             'alta',  1),
  ('Computer will not turn on',  'media', 1),
  ('No internet access',         'media', 1),
  ('Air conditioning',           'baixa', 1),
  ('Projector / TV',             'media', 0),
  ('Peripheral device',          'baixa', 0),
  ('Other',                      'media', 1);

INSERT INTO allowlist_rede (cidr, prefixo, descricao) VALUES
  ('10.3.0.0/16', '10.3.', 'FIAP labs (isolated network)'),
  ('10.0.0.0/16', '10.0.', 'Infrastructure VPC (AWS demo)');

INSERT INTO chamado (codigo, solicitante_id, solicitante_nome, sala_id, categoria_id, titulo, descricao, prioridade, status)
VALUES ('CHM-DEMO-0001', '00000000-0000-0000-0000-000000000003', 'Demo Student', 201,
        (SELECT id FROM categoria_problema WHERE nome = 'Forgotten password'),
        'Forgotten password', 'I cannot sign in to the computer in room 201.', 'alta', 'aberto');
INSERT INTO conversa (chamado_id) VALUES ((SELECT id FROM chamado WHERE codigo = 'CHM-DEMO-0001'));
INSERT INTO chamado_evento (chamado_id, tipo, ator_id, ator_nome)
VALUES ((SELECT id FROM chamado WHERE codigo = 'CHM-DEMO-0001'), 'aberto',
        '00000000-0000-0000-0000-000000000003', 'Demo Student');
