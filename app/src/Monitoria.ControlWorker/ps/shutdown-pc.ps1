param(
  [Parameter(Mandatory = $true)][string]$Ip,
  [string]$User = "Administrator"
)
# Agentless operating-system shutdown through WinRM. In the AWS demo this moves the
# instance into the stopped state, representing a real power-off operation.
$ErrorActionPreference = "Stop"
$pw   = ConvertTo-SecureString $env:PCPW -AsPlainText -Force
$cred = New-Object System.Management.Automation.PSCredential($User, $pw)
Invoke-Command -ComputerName $Ip -Credential $cred -Authentication Negotiate -ErrorAction Stop -ScriptBlock {
  shutdown /s /f /t 0
}
"ok"
