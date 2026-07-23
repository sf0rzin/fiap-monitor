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
                    "SELECT CAST(CASE WHEN EXISTS (SELECT 1 FROM allowlist_rede WHERE ativo = 1 AND @ip LIKE prefixo + '%') THEN 1 ELSE 0 END AS BIT)",
                    new { ip });
        }

        public static ResultadoHealth Registrar(JObject j, string ipOrigem)
        {
            var ipMaquina = (string)j["ip"];
            using (var c = Db.Open())
            {
                var maqId = c.QueryFirstOrDefault<Guid?>(
                    "SELECT id FROM maquina WHERE ip = @ip", new { ip = ipMaquina });
                if (maqId == null) return null;

                // Reported components use the type|identifier format.
                var reportados = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                if (j["componentes"] is JArray comps)
                    foreach (var cc in comps)
                        reportados.Add((string)cc["tipo"] + "|" + (string)cc["identificador"]);

                // Compare reported inventory with the expected baseline for theft detection.
                var baseline = c.Query(
                    "SELECT tipo, identificador FROM inventario_componente WHERE maquina_id = @m AND esperado = 1",
                    new { m = maqId }).ToList();

                var faltando = new List<string>();
                foreach (var b in baseline)
                {
                    string tipo = b.tipo, id = b.identificador;
                    bool presente = reportados.Contains(tipo + "|" + id);
                    c.Execute(
                        "UPDATE inventario_componente SET presente = @p, detectado_em = SYSUTCDATETIME() WHERE maquina_id = @m AND tipo = @t AND identificador = @i",
                        new { p = presente, m = maqId, t = tipo, i = id });
                    if (!presente) faltando.Add(tipo + " " + id);
                }
                string alerta = faltando.Count > 0 ? "Possible theft: " + string.Join(", ", faltando) : null;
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

                // Upsert current state using SQL Server MERGE instead of PostgreSQL ON CONFLICT.
                c.Execute(@"
                    MERGE health_snapshot_atual AS t
                    USING (SELECT @m AS maquina_id) AS s ON t.maquina_id = s.maquina_id
                    WHEN MATCHED THEN UPDATE SET
                        coletado_em = SYSUTCDATETIME(), online = @online, cpu_pct = @cpu, mem_pct = @mem,
                        disco_livre_gb = @disco, temp_cpu_c = @temp, uptime_seg = @uptime, usuario_logado = @usuario,
                        componentes_ok = @compOk, alerta = @alerta
                    WHEN NOT MATCHED THEN INSERT
                        (maquina_id, coletado_em, online, cpu_pct, mem_pct, disco_livre_gb, temp_cpu_c, uptime_seg, usuario_logado, componentes_ok, alerta)
                        VALUES (@m, SYSUTCDATETIME(), @online, @cpu, @mem, @disco, @temp, @uptime, @usuario, @compOk, @alerta);", p);

                c.Execute(@"
                    INSERT INTO health_snapshot
                        (maquina_id, coletado_em, online, cpu_pct, mem_pct, disco_livre_gb, temp_cpu_c, uptime_seg, payload)
                    VALUES (@m, SYSUTCDATETIME(), @online, @cpu, @mem, @disco, @temp, @uptime, @payload)",
                    new { p.m, p.online, p.cpu, p.mem, p.disco, p.temp, p.uptime, payload = j.ToString() });

                c.Execute(@"
                    INSERT INTO auditoria (ator, acao, alvo_ip, decisao, motivo, ip_origem)
                    VALUES (@ator, 'health.report', @alvo, @decisao, @motivo, @ipo)",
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
