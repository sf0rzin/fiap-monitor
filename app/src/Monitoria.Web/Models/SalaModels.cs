using System;
using System.Collections.Generic;

namespace Monitoria.Web.Models
{
    public class Sala
    {
        public int Id { get; set; }
        public int Numero { get; set; }
        public int AndarId { get; set; }
        public int AndarNumero { get; set; }
        public string NetblockCidr { get; set; }
        public string IpProfessor { get; set; }
        public int QtdMaquinas { get; set; }
        public int QtdOnline { get; set; }
        public int QtdAlertas { get; set; }
    }

    public class MaquinaVm
    {
        public int NumeroNaSala { get; set; }
        public string Papel { get; set; }
        public string Hostname { get; set; }
        public string Ip { get; set; }
        public string Mac { get; set; }
        public bool Online { get; set; }
        public double? CpuPct { get; set; }
        public double? MemPct { get; set; }
        public double? DiscoLivreGb { get; set; }
        public double? TempCpuC { get; set; }
        public long? UptimeSeg { get; set; }
        public DateTime? ColetadoEm { get; set; }
        public bool? ComponentesOk { get; set; }
        public string Alerta { get; set; }
        public string Patrimonio { get; set; }
        public string UsuarioLogado { get; set; }
    }

    public class SalaDetalhe
    {
        public Sala Sala { get; set; }
        public List<MaquinaVm> Maquinas { get; set; }
    }
}
