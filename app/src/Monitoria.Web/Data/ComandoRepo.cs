using System;
using System.Collections.Generic;
using System.Linq;
using Dapper;

namespace Monitoria.Web.Data
{
    public class ComandoFila
    {
        public long Id { get; set; }
        public string Tipo { get; set; }
        public Guid MaquinaId { get; set; }
        public string Ip { get; set; }
        public string Mac { get; set; }
    }

    public static class ComandoRepo
    {
        // Enfileira um comando (wol/shutdown) para todas as máquinas ativas da sala.
        public static int EnfileirarParaSala(int numeroSala, string tipo, Guid solicitanteId)
        {
            using (var c = Db.Open())
                return c.Execute(@"
                    INSERT INTO comando_maquina (maquina_id, sala_id, tipo, solicitante_id, servidor_relay_id, deadline_at)
                    SELECT m.id, m.sala_id, @tipo, @sol, rs.relay_id, DATEADD(SECOND, 60, SYSUTCDATETIME())
                    FROM maquina m
                    JOIN sala s ON s.id = m.sala_id
                    LEFT JOIN relay_sala rs ON rs.sala_id = m.sala_id
                    WHERE s.numero = @numero AND m.ativa = 1",
                    new { numero = numeroSala, tipo, sol = solicitanteId });
        }

        // Enfileira um comando para UMA máquina (controle por PC).
        public static int EnfileirarParaMaquina(int numeroSala, int numeroNaSala, string tipo, Guid solicitanteId)
        {
            using (var c = Db.Open())
                return c.Execute(@"
                    INSERT INTO comando_maquina (maquina_id, sala_id, tipo, solicitante_id, servidor_relay_id, deadline_at)
                    SELECT m.id, m.sala_id, @tipo, @sol, rs.relay_id, DATEADD(SECOND, 60, SYSUTCDATETIME())
                    FROM maquina m
                    JOIN sala s ON s.id = m.sala_id
                    LEFT JOIN relay_sala rs ON rs.sala_id = m.sala_id
                    WHERE s.numero = @numero AND m.numero_na_sala = @pc AND m.ativa = 1",
                    new { numero = numeroSala, pc = numeroNaSala, tipo, sol = solicitanteId });
        }

        // O relay PUXA a fila: marca os pendentes como 'enviado' e os retorna (pull-only).
        // ESCOPADO por relay (X-Relay-Id): cada servidor só puxa os comandos da SUA sala.
        // Sem relayId válido -> nada (default seguro, evita corrida).
        public static List<ComandoFila> Fila(string relayId)
        {
            using (var c = Db.Open())
                return c.Query<ComandoFila>(@"
                    DECLARE @out TABLE (Id BIGINT, Tipo NVARCHAR(20), MaquinaId UNIQUEIDENTIFIER);
                    UPDATE c SET status = 'enviado', enviado_em = SYSUTCDATETIME()
                    OUTPUT inserted.id, inserted.tipo, inserted.maquina_id INTO @out
                    FROM comando_maquina c
                    WHERE c.status = 'enfileirado' AND c.servidor_relay_id = CAST(@rid AS UNIQUEIDENTIFIER);
                    SELECT o.Id, o.Tipo, o.MaquinaId, m.ip AS Ip, m.mac AS Mac
                    FROM @out o JOIN maquina m ON m.id = o.MaquinaId;",
                    new { rid = relayId }).ToList();
        }

        // O relay confirma a execução. Em executado, reflete o estado de energia da máquina.
        public static void Ack(long id, string status, string resultadoJson)
        {
            using (var c = Db.Open())
            {
                var row = c.QueryFirstOrDefault(@"
                    UPDATE comando_maquina SET status = @st, finalizado_em = SYSUTCDATETIME(), resultado = @res
                    OUTPUT inserted.tipo AS tipo, inserted.maquina_id AS maquinaid
                    WHERE id = @id", new { id, st = status, res = resultadoJson });
                if (row == null) return;

                if (status == "executado")
                {
                    string tipo = row.tipo;
                    Guid maq = row.maquinaid;
                    if (tipo == "wol" || tipo == "shutdown" || tipo == "reboot")
                    {
                        bool online = tipo != "shutdown"; // wol/reboot -> ligado; shutdown -> desligado
                        c.Execute("UPDATE health_snapshot_atual SET online = @on, coletado_em = SYSUTCDATETIME() WHERE maquina_id = @m",
                            new { on = online, m = maq });
                    }
                }

                c.Execute(@"INSERT INTO auditoria (ator, acao, decisao, motivo, comando_id, resultado)
                            VALUES ('relay', 'comando.ack', 'permitido', @st, @id, @res)",
                    new { st = status, id, res = resultadoJson });
            }
        }
    }
}
