-- seed-202.sql — Sala 202: réplica fiel com 3 PCs WINDOWS reais (agentless via WinRM).
-- Aditivo e idempotente: pode rodar na base já populada (sala 201 intacta).
-- 10.3.SALA.MAQUINA → .100 professor (sempre ligado), .101/.102 alunos.

-- ---------- Sala 202 (mesmo andar 2) ----------
INSERT INTO sala (id, numero, andar_id, netblock_cidr, ip_professor) VALUES
  (202, 202, 2, '10.3.22.0/24', '10.3.22.100')
ON CONFLICT (id) DO NOTHING;

-- ---------- "Relay" lógico da 202 = o servidor de CONTROLE Windows ----------
INSERT INTO servidor_relay (id, nome, online, ultimo_ping) VALUES
  ('00000000-0000-0000-0000-0000000000bb', 'control-202', TRUE, now())
ON CONFLICT (id) DO NOTHING;
INSERT INTO relay_sala (relay_id, sala_id) VALUES
  ('00000000-0000-0000-0000-0000000000bb', 202)
ON CONFLICT DO NOTHING;

-- ---------- Máquinas Windows da 202 (MAC 0a:03:16:xx = 10.3.22.xx) ----------
INSERT INTO maquina (id, sala_id, numero_na_sala, papel, hostname, ip, mac, patrimonio) VALUES
  ('00000000-0000-0000-0000-000000020100', 202, 100, 'professor', 'PROF-202',   '10.3.22.100', '02:00:0a:03:16:64', 'PAT-202-100'),
  ('00000000-0000-0000-0000-000000020101', 202, 101, 'aluno',     'ALN-202-01', '10.3.22.101', '02:00:0a:03:16:65', 'PAT-202-101'),
  ('00000000-0000-0000-0000-000000020102', 202, 102, 'aluno',     'ALN-202-02', '10.3.22.102', '02:00:0a:03:16:66', 'PAT-202-102')
ON CONFLICT (id) DO NOTHING;

-- ---------- Health inicial (o worker sobrescreve com dados REAIS via WinRM em ~30s) ----------
INSERT INTO health_snapshot_atual (maquina_id, coletado_em, online, cpu_pct, mem_pct, disco_livre_gb, temp_cpu_c, uptime_seg, usuario_logado, componentes_ok, alerta) VALUES
  ('00000000-0000-0000-0000-000000020100', now(), TRUE,  0, 0, 0, NULL, 0, NULL, TRUE, NULL),
  ('00000000-0000-0000-0000-000000020101', now(), TRUE,  0, 0, 0, NULL, 0, NULL, TRUE, NULL),
  ('00000000-0000-0000-0000-000000020102', now(), FALSE, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL)
ON CONFLICT (maquina_id) DO NOTHING;

-- ---------- Inventário baseline da .101 (alvo da demo de furto) ----------
-- Espelha C:\inventario-fiap.txt do PC; "tirar" RAM-8GB-SN-BBB222 no PC dispara o alerta.
INSERT INTO inventario_componente (maquina_id, tipo, identificador, esperado, presente, detectado_em) VALUES
  ('00000000-0000-0000-0000-000000020101', 'ram',   'RAM-8GB-SN-AAA111', TRUE, TRUE, now()),
  ('00000000-0000-0000-0000-000000020101', 'ram',   'RAM-8GB-SN-BBB222', TRUE, TRUE, now()),
  ('00000000-0000-0000-0000-000000020101', 'disco', 'SSD-256-SN-CCC333', TRUE, TRUE, now()),
  ('00000000-0000-0000-0000-000000020101', 'gpu',   'IGPU-INTEL-UHD',    TRUE, TRUE, now())
ON CONFLICT DO NOTHING;
