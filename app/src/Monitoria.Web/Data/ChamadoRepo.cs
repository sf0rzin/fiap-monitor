using System;
using System.Collections.Generic;
using System.Linq;
using Dapper;
using Monitoria.Web.Models;

namespace Monitoria.Web.Data
{
    public static class ChamadoRepo
    {
        private const string SelectItem = @"
            SELECT ch.id, ch.codigo, ch.solicitante_nome AS SolicitanteNome, s.numero AS SalaNumero,
                   a.numero AS AndarNumero, ch.titulo, ch.descricao, cp.nome AS Categoria,
                   ch.prioridade, ch.status AS Status, u.nome AS MonitorNome,
                   ch.encaminhado_suporte AS EncaminhadoSuporte, ch.aberto_em AS AbertoEm
            FROM chamado ch
            JOIN sala s ON s.id = ch.sala_id
            JOIN andar a ON a.id = s.andar_id
            LEFT JOIN categoria_problema cp ON cp.id = ch.categoria_id
            LEFT JOIN usuario u ON u.id = ch.monitor_assumiu_id";

        public static List<CategoriaItem> Categorias()
        {
            using (var c = Db.Open())
                return c.Query<CategoriaItem>("SELECT id, nome FROM categoria_problema ORDER BY id").ToList();
        }

        public static ChamadoCriado Criar(string nome, int salaNumero, short? categoriaId, string titulo, string descricao)
        {
            using (var c = Db.Open())
            {
                var novo = c.QueryFirst(@"
                    INSERT INTO chamado (codigo, solicitante_nome, sala_id, categoria_id, titulo, descricao, prioridade, status, origem)
                    OUTPUT inserted.id, inserted.codigo
                    SELECT 'CHM-' + FORMAT(SYSUTCDATETIME(),'yyMMdd-HHmmssffffff'), @nome, s.id, @cat, @titulo, @desc,
                           COALESCE((SELECT prioridade_padrao FROM categoria_problema WHERE id = @cat), 'media'), 'aberto', 'web'
                    FROM sala s WHERE s.numero = @sala", new { sala = salaNumero, nome, cat = categoriaId, titulo, desc = descricao });

                long id = (long)novo.id;
                string codigo = (string)novo.codigo;
                c.Execute("INSERT INTO conversa (chamado_id) VALUES (@id)", new { id });
                c.Execute("INSERT INTO chamado_evento (chamado_id, tipo, ator_nome) VALUES (@id, 'aberto', @nome)", new { id, nome });
                // Seed the chat with an immediate acknowledgement for the student.
                c.Execute(@"INSERT INTO mensagem_chat (conversa_id, autor_nome, autor_papel, corpo)
                            SELECT cv.id, 'System', 'sistema', 'We received your request. You are in the queue and a monitor will reply here shortly.'
                            FROM conversa cv WHERE cv.chamado_id = @id", new { id });
                return new ChamadoCriado { Id = id, Codigo = codigo };
            }
        }

        public static List<ChamadoItem> FilaPorAndar(int andarNumero, bool somenteAtivos)
        {
            var filtro = somenteAtivos ? " AND ch.status IN ('aberto','em_atendimento') " : " ";
            using (var c = Db.Open())
                return c.Query<ChamadoItem>(SelectItem + @"
                    WHERE a.numero = @andar " + filtro + @"
                    ORDER BY CASE WHEN ch.status = 'aberto' THEN 0 ELSE 1 END,
                             CASE ch.prioridade WHEN 'alta' THEN 0 WHEN 'media' THEN 1 ELSE 2 END,
                             ch.aberto_em", new { andar = andarNumero }).ToList();
        }

        // Requests escalated to IT support across all floors.
        public static List<ChamadoItem> FilaSuporte()
        {
            using (var c = Db.Open())
                return c.Query<ChamadoItem>(SelectItem + " WHERE ch.encaminhado_suporte = 1 ORDER BY ch.aberto_em DESC").ToList();
        }

        public static bool Assumir(long id, Guid monitorId, string monitorNome)
        {
            using (var c = Db.Open())
            {
                var n = c.Execute(@"UPDATE chamado SET status = 'em_atendimento', monitor_assumiu_id = @m, assumido_em = SYSUTCDATETIME()
                                    WHERE id = @id AND status = 'aberto'", new { id, m = monitorId });
                if (n == 0) return false;
                c.Execute("INSERT INTO chamado_evento (chamado_id, tipo, ator_id, ator_nome) VALUES (@id, 'assumido', @m, @nome)",
                    new { id, m = monitorId, nome = monitorNome });
                return true;
            }
        }

        public static ChamadoDetalhe PorId(long id) { return DetalheInterno("ch.id = @k", new { k = id }); }
        public static ChamadoDetalhe PorCodigo(string codigo) { return DetalheInterno("ch.codigo = @k", new { k = codigo }); }

        private static ChamadoDetalhe DetalheInterno(string where, object p)
        {
            using (var c = Db.Open())
            {
                var ch = c.QueryFirstOrDefault<ChamadoItem>(SelectItem + " WHERE " + where, p);
                if (ch == null) return null;
                var msgs = c.Query<MensagemVm>(@"
                    SELECT mc.autor_nome AS AutorNome, mc.autor_papel AS AutorPapel, mc.corpo AS Corpo, mc.enviada_em AS EnviadaEm
                    FROM mensagem_chat mc JOIN conversa cv ON cv.id = mc.conversa_id
                    WHERE cv.chamado_id = @id ORDER BY mc.enviada_em", new { id = ch.Id }).ToList();
                return new ChamadoDetalhe { Chamado = ch, Mensagens = msgs };
            }
        }

        public static MensagemVm AddMensagem(long chamadoId, Guid? autorId, string autorNome, string autorPapel, string corpo)
        {
            using (var c = Db.Open())
            {
                var row = c.QueryFirst(@"
                    INSERT INTO mensagem_chat (conversa_id, autor_id, autor_nome, autor_papel, corpo)
                    OUTPUT inserted.enviada_em
                    SELECT cv.id, @aid, @nome, @papel, @corpo FROM conversa cv WHERE cv.chamado_id = @cid",
                    new { cid = chamadoId, aid = autorId, nome = autorNome, papel = autorPapel, corpo });
                return new MensagemVm { AutorNome = autorNome, AutorPapel = autorPapel, Corpo = corpo, EnviadaEm = (DateTime)row.enviada_em };
            }
        }

        public static void Resolver(long id, Guid monitorId)
        {
            using (var c = Db.Open())
            {
                c.Execute("UPDATE chamado SET status = 'resolvido', resolvido_em = SYSUTCDATETIME() WHERE id = @id", new { id });
                c.Execute("INSERT INTO chamado_evento (chamado_id, tipo, ator_id) VALUES (@id, 'resolvido', @m)", new { id, m = monitorId });
            }
        }

        public static void Encaminhar(long id, Guid monitorId)
        {
            using (var c = Db.Open())
            {
                c.Execute("UPDATE chamado SET encaminhado_suporte = 1 WHERE id = @id", new { id });
                c.Execute(@"INSERT INTO chamado_evento (chamado_id, tipo, ator_id, detalhe)
                            VALUES (@id, 'encaminhado', @m, '{""destino"":""Movidesk""}')", new { id, m = monitorId });
            }
        }
    }
}
