param(
  [Parameter(Mandatory = $true)][string]$Ip,
  [string]$User = "Administrator"
)
# Sonda de SAÚDE agentless: o servidor de controle entra por WinRM nativo no PC,
# coleta CPU/RAM/disco/uptime/usuário + o "inventário" físico (p/ detecção de furto)
# e devolve JSON. NADA é instalado no PC — Invoke-Command roda e sai.
$ErrorActionPreference = "Stop"
try {
  $pw   = ConvertTo-SecureString $env:PCPW -AsPlainText -Force
  $cred = New-Object System.Management.Automation.PSCredential($User, $pw)

  $d = Invoke-Command -ComputerName $Ip -Credential $cred -Authentication Negotiate -ErrorAction Stop -ScriptBlock {
    $os   = Get-CimInstance Win32_OperatingSystem
    $cpu  = (Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average
    $disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
    $cs   = Get-CimInstance Win32_ComputerSystem

    $inv = @()
    if (Test-Path C:\inventario-fiap.txt) {
      foreach ($l in Get-Content C:\inventario-fiap.txt) {
        if ($l -match '\|') {
          $p = $l -split '\|', 2
          $inv += [pscustomobject]@{ tipo = $p[0]; identificador = $p[1] }
        }
      }
    }

    [pscustomobject]@{
      cpu_pct        = [math]::Round([double]$cpu, 1)
      mem_pct        = [math]::Round((1 - ($os.FreePhysicalMemory / $os.TotalVisibleMemorySize)) * 100, 1)
      disco_livre_gb = [math]::Round($disk.FreeSpace / 1GB, 1)
      uptime_seg     = [int]((Get-Date) - $os.LastBootUpTime).TotalSeconds
      usuario_logado = $cs.UserName
      componentes    = $inv
    }
  }

  [pscustomobject]@{
    online         = $true
    cpu_pct        = $d.cpu_pct
    mem_pct        = $d.mem_pct
    disco_livre_gb = $d.disco_livre_gb
    uptime_seg     = $d.uptime_seg
    usuario_logado = $d.usuario_logado
    componentes    = $d.componentes
  } | ConvertTo-Json -Compress -Depth 5
}
catch {
  # PC inacessível (desligado) ou auth falhou — reporta offline + motivo (p/ diagnóstico).
  [pscustomobject]@{ online = $false; erro = $_.Exception.Message } | ConvertTo-Json -Compress
}
