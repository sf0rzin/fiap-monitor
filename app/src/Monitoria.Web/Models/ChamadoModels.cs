using System;
using System.Collections.Generic;

namespace Monitoria.Web.Models
{
    public class ChamadoItem
    {
        public long Id { get; set; }
        public string Codigo { get; set; }
        public string SolicitanteNome { get; set; }
        public int SalaNumero { get; set; }
        public int AndarNumero { get; set; }
        public string Titulo { get; set; }
        public string Descricao { get; set; }
        public string Categoria { get; set; }
        public string Prioridade { get; set; }
        public string Status { get; set; }
        public string MonitorNome { get; set; }
        public bool EncaminhadoSuporte { get; set; }
        public DateTime AbertoEm { get; set; }
    }

    public class MensagemVm
    {
        public string AutorNome { get; set; }
        public string AutorPapel { get; set; }
        public string Corpo { get; set; }
        public DateTime EnviadaEm { get; set; }
    }

    public class ChamadoDetalhe
    {
        public ChamadoItem Chamado { get; set; }
        public List<MensagemVm> Mensagens { get; set; }
    }

    public class CategoriaItem
    {
        public short Id { get; set; }
        public string Nome { get; set; }
    }

    public class ChamadoCriado
    {
        public long Id { get; set; }
        public string Codigo { get; set; }
    }
}
