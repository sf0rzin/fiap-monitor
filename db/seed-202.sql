-- Room 202: three Windows computers controlled agentlessly through WinRM.
-- Additive and idempotent; room 201 remains unchanged.
-- 10.3.ROOM.MACHINE: teacher .100 and students .101/.102.

-- ---------- Room 202 on floor 2 ----------
INSERT INTO sala (id, numero, andar_id, netblock_cidr, ip_professor) VALUES
  (202, 202, 2, '10.3.22.0/24', '10.3.22.100')
ON CONFLICT (id) DO NOTHING;

-- ---------- Room 202 logical relay is the Windows control server ----------
INSERT INTO servidor_relay (id, nome, online, ultimo_ping) VALUES
  ('00000000-0000-0000-0000-0000000000bb', 'control-202', TRUE, now())
ON CONFLICT (id) DO NOTHING;
INSERT INTO relay_sala (relay_id, sala_id) VALUES
  ('00000000-0000-0000-0000-0000000000bb', 202)
ON CONFLICT DO NOTHING;

-- ---------- Room 202 Windows computers ----------
INSERT INTO maquina (id, sala_id, numero_na_sala, papel, hostname, ip, mac, patrimonio) VALUES
  ('00000000-0000-0000-0000-000000020100', 202, 100, 'professor', 'PROF-202',   '10.3.22.100', '02:00:0a:03:16:64', 'PAT-202-100'),
  ('00000000-0000-0000-0000-000000020101', 202, 101, 'aluno',     'ALN-202-01', '10.3.22.101', '02:00:0a:03:16:65', 'PAT-202-101'),
  ('00000000-0000-0000-0000-000000020102', 202, 102, 'aluno',     'ALN-202-02', '10.3.22.102', '02:00:0a:03:16:66', 'PAT-202-102')
ON CONFLICT (id) DO NOTHING;

-- ---------- Initial health is replaced by live WinRM reports within about 30 seconds ----------
INSERT INTO health_snapshot_atual (maquina_id, coletado_em, online, cpu_pct, mem_pct, disco_livre_gb, temp_cpu_c, uptime_seg, usuario_logado, componentes_ok, alerta) VALUES
  ('00000000-0000-0000-0000-000000020100', now(), TRUE,  0, 0, 0, NULL, 0, NULL, TRUE, NULL),
  ('00000000-0000-0000-0000-000000020101', now(), TRUE,  0, 0, 0, NULL, 0, NULL, TRUE, NULL),
  ('00000000-0000-0000-0000-000000020102', now(), FALSE, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL)
ON CONFLICT (maquina_id) DO NOTHING;

-- ---------- Expected inventory for the .101 theft scenario ----------
-- Mirrors C:\fiap-inventory.txt; removing RAM-8GB-SN-BBB222 triggers the alert.
INSERT INTO inventario_componente (maquina_id, tipo, identificador, esperado, presente, detectado_em) VALUES
  ('00000000-0000-0000-0000-000000020101', 'ram',   'RAM-8GB-SN-AAA111', TRUE, TRUE, now()),
  ('00000000-0000-0000-0000-000000020101', 'ram',   'RAM-8GB-SN-BBB222', TRUE, TRUE, now()),
  ('00000000-0000-0000-0000-000000020101', 'disco', 'SSD-256-SN-CCC333', TRUE, TRUE, now()),
  ('00000000-0000-0000-0000-000000020101', 'gpu',   'IGPU-INTEL-UHD',    TRUE, TRUE, now())
ON CONFLICT DO NOTHING;
