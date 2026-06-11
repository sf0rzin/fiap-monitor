using System.Collections.Generic;
using System.Linq;
using Dapper;
using Monitoria.Web.Models;

namespace Monitoria.Web.Data
{
    public static class SalasRepo
    {
        public static List<Sala> SalasDoAndar(int andarNumero)
        {
            const string sql = @"
                SELECT s.id, s.numero, s.andar_id AS AndarId, a.numero AS AndarNumero,
                       s.netblock_cidr AS NetblockCidr, s.ip_professor AS IpProfessor,
                       (SELECT count(*) FROM maquina m WHERE m.sala_id = s.id) AS QtdMaquinas,
                       (SELECT count(*) FROM maquina m JOIN health_snapshot_atual h ON h.maquina_id = m.id
                          WHERE m.sala_id = s.id AND h.online = 1) AS QtdOnline,
                       (SELECT count(*) FROM maquina m JOIN health_snapshot_atual h ON h.maquina_id = m.id
                          WHERE m.sala_id = s.id AND h.alerta IS NOT NULL) AS QtdAlertas
                FROM sala s JOIN andar a ON a.id = s.andar_id
                WHERE a.numero = @andarNumero
                ORDER BY s.numero";
            using (var c = Db.Open())
                return c.Query<Sala>(sql, new { andarNumero }).ToList();
        }

        public static SalaDetalhe Detalhe(int numeroSala)
        {
            using (var c = Db.Open())
            {
                const string sqlSala = @"
                    SELECT s.id, s.numero, s.andar_id AS AndarId, a.numero AS AndarNumero,
                           s.netblock_cidr AS NetblockCidr, s.ip_professor AS IpProfessor
                    FROM sala s JOIN andar a ON a.id = s.andar_id WHERE s.numero = @numeroSala";
                var sala = c.QueryFirstOrDefault<Sala>(sqlSala, new { numeroSala });
                if (sala == null) return null;

                const string sqlMaqs = @"
                    SELECT m.numero_na_sala AS NumeroNaSala, m.papel AS Papel, m.hostname AS Hostname,
                           m.ip AS Ip, m.mac AS Mac, m.patrimonio AS Patrimonio,
                           CAST(COALESCE(h.online, 0) AS BIT) AS Online,
                           CAST(h.cpu_pct AS FLOAT) AS CpuPct, CAST(h.mem_pct AS FLOAT) AS MemPct,
                           CAST(h.disco_livre_gb AS FLOAT) AS DiscoLivreGb, CAST(h.temp_cpu_c AS FLOAT) AS TempCpuC,
                           h.uptime_seg AS UptimeSeg, h.coletado_em AS ColetadoEm, h.usuario_logado AS UsuarioLogado,
                           h.componentes_ok AS ComponentesOk, h.alerta AS Alerta
                    FROM maquina m
                    LEFT JOIN health_snapshot_atual h ON h.maquina_id = m.id
                    WHERE m.sala_id = @salaId
                    ORDER BY m.numero_na_sala";
                var maqs = c.Query<MaquinaVm>(sqlMaqs, new { salaId = sala.Id }).ToList();
                return new SalaDetalhe { Sala = sala, Maquinas = maqs };
            }
        }
    }
}
