param(
  [Parameter(Mandatory = $true)][string]$Ip,
  [string]$User = "Administrator"
)
# DESLIGAR agentless: shutdown REAL do SO via WinRM (idêntico ao 'shutdown -m' da FIAP).
# Na AWS isso faz a instância entrar em 'stopped' — energia real desligada.
$ErrorActionPreference = "Stop"
$pw   = ConvertTo-SecureString $env:PCPW -AsPlainText -Force
$cred = New-Object System.Management.Automation.PSCredential($User, $pw)
Invoke-Command -ComputerName $Ip -Credential $cred -Authentication Negotiate -ErrorAction Stop -ScriptBlock {
  shutdown /s /f /t 0
}
"ok"
