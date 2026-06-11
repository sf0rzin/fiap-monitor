-- seed.sql (SQL Server) — estado inicial determinístico (porte do seed Postgres).

INSERT INTO usuario (id, email, nome, ra) VALUES
  ('00000000-0000-0000-0000-000000000001', 'monitor.andar2@fiap.com.br', 'Monitor do 2º Andar', NULL),
  ('00000000-0000-0000-0000-000000000002', 'coordenador@fiap.com.br',    'Coordenador da Monitoria', NULL),
  ('00000000-0000-0000-0000-000000000003', 'aluno.demo@fiap.com.br',     'Aluno Demonstração', 'RM550000');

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
  ('Esqueci a senha',            'alta',  1),
  ('Conta bloqueada',            'alta',  1),
  ('Computador não liga',        'media', 1),
  ('Sem acesso à internet',      'media', 1),
  ('Ar-condicionado',            'baixa', 1),
  ('Projetor / TV',              'media', 0),
  ('Periférico (mouse/teclado)', 'baixa', 0),
  ('Outro',                      'media', 1);

INSERT INTO allowlist_rede (cidr, prefixo, descricao) VALUES
  ('10.3.0.0/16', '10.3.', 'Salas FIAP (rede isolada)'),
  ('10.0.0.0/16', '10.0.', 'VPC de infra (demo AWS)');

INSERT INTO chamado (codigo, solicitante_id, solicitante_nome, sala_id, categoria_id, titulo, descricao, prioridade, status)
VALUES ('CHM-DEMO-0001', '00000000-0000-0000-0000-000000000003', 'Aluno Demonstração', 201,
        (SELECT id FROM categoria_problema WHERE nome = 'Esqueci a senha'),
        'Esqueci minha senha', 'Não consigo logar no computador da sala 201.', 'alta', 'aberto');
INSERT INTO conversa (chamado_id) VALUES ((SELECT id FROM chamado WHERE codigo = 'CHM-DEMO-0001'));
INSERT INTO chamado_evento (chamado_id, tipo, ator_id, ator_nome)
VALUES ((SELECT id FROM chamado WHERE codigo = 'CHM-DEMO-0001'), 'aberto',
        '00000000-0000-0000-0000-000000000003', 'Aluno Demonstração');
