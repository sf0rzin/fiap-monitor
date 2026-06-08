using System;
using System.Collections.Generic;
using System.Linq;
using Dapper;
using Newtonsoft.Json.Linq;

namespace Monitoria.Web.Data
{
    public class ResultadoHealth { public string Alerta { get; set; } }

    public static class HealthRepo
    {
        public static bool IpPermitido(string ip)
        {
            using (var c = Db.Open())
                return c.ExecuteScalar<bool>(
                    "SELECT EXISTS(SELECT 1 FROM allowlist_rede WHERE ativo AND cidr >>= cast(@ip AS inet))",
                    new { ip });
        }

        public static ResultadoHealth Registrar(JObject j, string ipOrigem)
        {
            var ipMaquina = (string)j["ip"];
            using (var c = Db.Open())
            {
                var maqId = c.QueryFirstOrDefault<Guid?>(
                    "SELECT id FROM maquina WHERE host(ip) = @ip", new { ip = ipMaquina });
                if (maqId == null) return null;

                // Componentes reportados (tipo|identificador).
                var reportados = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                if (j["componentes"] is JArray comps)
                    foreach (var cc in comps)
                        reportados.Add((string)cc["tipo"] + "|" + (string)cc["identificador"]);

                // Diff contra o baseline esperado -> detecção de furto.
                var baseline = c.Query(
                    "SELECT tipo, identificador FROM inventario_componente WHERE maquina_id = @m AND esperado = true",
                    new { m = maqId }).ToList();

                var faltando = new List<string>();
                foreach (var b in baseline)
                {
                    string tipo = b.tipo, id = b.identificador;
                    bool presente = reportados.Contains(tipo + "|" + id);
                    c.Execute(
                        "UPDATE inventario_componente SET presente = @p, detectado_em = now() WHERE maquina_id = @m AND tipo = @t AND identificador = @i",
                        new { p = presente, m = maqId, t = tipo, i = id });
                    if (!presente) faltando.Add(tipo + " " + id);
                }
                string alerta = faltando.Count > 0 ? "Possível furto: " + string.Join(", ", faltando) : null;
                bool compOk = faltando.Count == 0;

                var p = new
                {
                    m = maqId,
                    online = (bool?)j["online"] ?? true,
                    cpu = (double?)j["cpu_pct"],
                    mem = (double?)j["mem_pct"],
                    disco = (double?)j["disco_livre_gb"],
                    temp = (double?)j["temp_cpu_c"],
                    uptime = (long?)j["uptime_seg"],
                    usuario = (string)j["usuario_logado"],
                    compOk,
                    alerta
                };

                c.Execute(@"
                    INSERT INTO health_snapshot_atual
                        (maquina_id, coletado_em, online, cpu_pct, mem_pct, disco_livre_gb, temp_cpu_c, uptime_seg, usuario_logado, componentes_ok, alerta)
                    VALUES (@m, now(), @online, @cpu, @mem, @disco, @temp, @uptime, @usuario, @compOk, @alerta)
                    ON CONFLICT (maquina_id) DO UPDATE SET
                        coletado_em = EXCLUDED.coletado_em, online = EXCLUDED.online,
                        cpu_pct = EXCLUDED.cpu_pct, mem_pct = EXCLUDED.mem_pct,
                        disco_livre_gb = EXCLUDED.disco_livre_gb, temp_cpu_c = EXCLUDED.temp_cpu_c,
                        uptime_seg = EXCLUDED.uptime_seg, usuario_logado = EXCLUDED.usuario_logado,
                        componentes_ok = EXCLUDED.componentes_ok, alerta = EXCLUDED.alerta", p);

                c.Execute(@"
                    INSERT INTO health_snapshot
                        (maquina_id, coletado_em, online, cpu_pct, mem_pct, disco_livre_gb, temp_cpu_c, uptime_seg, payload)
                    VALUES (@m, now(), @online, @cpu, @mem, @disco, @temp, @uptime, cast(@payload AS jsonb))",
                    new { p.m, p.online, p.cpu, p.mem, p.disco, p.temp, p.uptime, payload = j.ToString() });

                c.Execute(@"
                    INSERT INTO auditoria (ator, acao, alvo_ip, decisao, motivo, ip_origem)
                    VALUES (@ator, 'health.report', cast(@alvo AS inet), @decisao, @motivo, cast(@ipo AS inet))",
                    new
                    {
                        ator = (string)j["hostname"],
                        alvo = ipMaquina,
                        decisao = alerta == null ? "permitido" : "alerta",
                        motivo = alerta,
                        ipo = ipOrigem
                    });

                return new ResultadoHealth { Alerta = alerta };
            }
        }
    }
}
