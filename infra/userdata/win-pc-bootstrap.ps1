<powershell>
# ============================================================================
# Boot de um PC de SALA (Windows) — RÉPLICA FIEL de um lab FIAP.
# AGENTLESS: aqui NÃO se instala nada de monitoria. Só habilitamos o WinRM
# nativo (o mesmo que um GPO liga no parque inteiro) pra o servidor de
# controle ler saúde e mandar desligar. Nenhum helper/serviço da solução.
# ============================================================================
Start-Transcript -Path C:\pc-bootstrap.log -Append

# 1) Senha conhecida do Administrator local (DEMO: workgroup; PROD: AD + gMSA).
net user Administrator "${admin_password}"

# 2) WinRM nativo (idêntico ao que a GPO habilita): serviço + listener HTTP 5985.
Enable-PSRemoting -Force -SkipNetworkProfileCheck
Set-Service -Name WinRM -StartupType Automatic
Start-Service WinRM

# Libera 5985 em qualquer perfil de rede (EC2 cai como "Public").
New-NetFirewallRule -DisplayName "WinRM-HTTP-5985" -Direction Inbound `
  -Action Allow -Protocol TCP -LocalPort 5985 -Profile Any -ErrorAction SilentlyContinue

# 3) Workgroup gotcha: sem isto, admin local NÃO recebe token cheio via rede
#    (UAC remote restriction) e o WMI/WinRM volta "Acesso negado".
New-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" `
  -Name "LocalAccountTokenFilterPolicy" -Value 1 -PropertyType DWord -Force | Out-Null

# 4) Hostname espelhando o padrão FIAP (10.3.SALA.MAQUINA -> nome legível).
$alvo = "${hostname}"
if ($env:COMPUTERNAME -ne $alvo) {
  Rename-Computer -NewName $alvo -Force -ErrorAction SilentlyContinue
}

# 5) "Inventário" físico simulado p/ a detecção de furto (a máquina é virtual na AWS;
#    o servidor lê estes pentes via WMI. Tirar 1 = disparar o alerta de furto na demo).
$inv = @"
RAM|RAM-8GB-SN-AAA111
RAM|RAM-8GB-SN-BBB222
disco|SSD-256-SN-CCC333
gpu|IGPU-INTEL-UHD
"@
Set-Content -Path C:\inventario-fiap.txt -Value $inv -Encoding ASCII

"ready" | Set-Content -Path C:\pc-bootstrap-done.txt
Stop-Transcript
</powershell>
<persist>true</persist>
