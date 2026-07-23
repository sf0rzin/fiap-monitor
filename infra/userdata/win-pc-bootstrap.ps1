<powershell>
# ============================================================================
# Bootstrap a Windows lab PC as a high-fidelity FIAP lab model.
# The design is agentless: only native WinRM is enabled, matching a typical GPO.
# The control server reads health data and sends shutdown commands without any
# solution-specific helper or service installed on the PC.
# ============================================================================
Start-Transcript -Path C:\pc-bootstrap.log -Append

# 1) Set the local administrator password (demo: workgroup; production: AD + gMSA).
net user Administrator "${admin_password}"

# 2) Enable native WinRM with its service and HTTP listener on port 5985.
Enable-PSRemoting -Force -SkipNetworkProfileCheck
Set-Service -Name WinRM -StartupType Automatic
Start-Service WinRM

# Allow port 5985 on every network profile because EC2 defaults to Public.
New-NetFirewallRule -DisplayName "WinRM-HTTP-5985" -Direction Inbound `
  -Action Allow -Protocol TCP -LocalPort 5985 -Profile Any -ErrorAction SilentlyContinue

# 3) Disable the workgroup UAC remote restriction so local administrators receive
#    a full network token and WMI/WinRM requests do not return Access denied.
New-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" `
  -Name "LocalAccountTokenFilterPolicy" -Value 1 -PropertyType DWord -Force | Out-Null

# 4) Set a readable hostname that mirrors FIAP's 10.3.LAB.MACHINE convention.
$alvo = "${hostname}"
if ($env:COMPUTERNAME -ne $alvo) {
  Rename-Computer -NewName $alvo -Force -ErrorAction SilentlyContinue
}

# 5) Store simulated physical inventory for component-theft detection. The AWS PC is
#    virtual, so the control server reads this list through WMI during the demo.
$inv = @"
RAM|RAM-8GB-SN-AAA111
RAM|RAM-8GB-SN-BBB222
disco|SSD-256-SN-CCC333
gpu|IGPU-INTEL-UHD
"@
Set-Content -Path C:\fiap-inventory.txt -Value $inv -Encoding ASCII

"ready" | Set-Content -Path C:\pc-bootstrap-done.txt
Stop-Transcript
</powershell>
<persist>true</persist>
