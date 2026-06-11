-- seed-202.sql (SQL Server) — sala 202 Windows (agentless). Aditivo e idempotente.

IF NOT EXISTS (SELECT 1 FROM sala WHERE id = 202)
  INSERT INTO sala (id, numero, andar_id, netblock_cidr, ip_professor)
  VALUES (202, 202, 2, '10.3.22.0/24', '10.3.22.100');

IF NOT EXISTS (SELECT 1 FROM servidor_relay WHERE id = '00000000-0000-0000-0000-0000000000bb')
  INSERT INTO servidor_relay (id, nome, online, ultimo_ping)
  VALUES ('00000000-0000-0000-0000-0000000000bb', 'control-202', 1, SYSUTCDATETIME());

IF NOT EXISTS (SELECT 1 FROM relay_sala WHERE relay_id = '00000000-0000-0000-0000-0000000000bb' AND sala_id = 202)
  INSERT INTO relay_sala (relay_id, sala_id) VALUES ('00000000-0000-0000-0000-0000000000bb', 202);

IF NOT EXISTS (SELECT 1 FROM maquina WHERE id = '00000000-0000-0000-0000-000000020100')
  INSERT INTO maquina (id, sala_id, numero_na_sala, papel, hostname, ip, mac, patrimonio) VALUES
    ('00000000-0000-0000-0000-000000020100', 202, 100, 'professor', 'PROF-202',   '10.3.22.100', '02:00:0a:03:16:64', 'PAT-202-100'),
    ('00000000-0000-0000-0000-000000020101', 202, 101, 'aluno',     'ALN-202-01', '10.3.22.101', '02:00:0a:03:16:65', 'PAT-202-101'),
    ('00000000-0000-0000-0000-000000020102', 202, 102, 'aluno',     'ALN-202-02', '10.3.22.102', '02:00:0a:03:16:66', 'PAT-202-102');

IF NOT EXISTS (SELECT 1 FROM health_snapshot_atual WHERE maquina_id = '00000000-0000-0000-0000-000000020100')
  INSERT INTO health_snapshot_atual (maquina_id, coletado_em, online, cpu_pct, mem_pct, disco_livre_gb, temp_cpu_c, uptime_seg, usuario_logado, componentes_ok, alerta) VALUES
    ('00000000-0000-0000-0000-000000020100', SYSUTCDATETIME(), 1, 0, 0, 0, NULL, 0, NULL, 1, NULL),
    ('00000000-0000-0000-0000-000000020101', SYSUTCDATETIME(), 1, 0, 0, 0, NULL, 0, NULL, 1, NULL),
    ('00000000-0000-0000-0000-000000020102', SYSUTCDATETIME(), 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL);

IF NOT EXISTS (SELECT 1 FROM inventario_componente WHERE maquina_id = '00000000-0000-0000-0000-000000020101')
  INSERT INTO inventario_componente (maquina_id, tipo, identificador, esperado, presente, detectado_em) VALUES
    ('00000000-0000-0000-0000-000000020101', 'ram',   'RAM-8GB-SN-AAA111', 1, 1, SYSUTCDATETIME()),
    ('00000000-0000-0000-0000-000000020101', 'ram',   'RAM-8GB-SN-BBB222', 1, 1, SYSUTCDATETIME()),
    ('00000000-0000-0000-0000-000000020101', 'disco', 'SSD-256-SN-CCC333', 1, 1, SYSUTCDATETIME()),
    ('00000000-0000-0000-0000-000000020101', 'gpu',   'IGPU-INTEL-UHD',    1, 1, SYSUTCDATETIME());
