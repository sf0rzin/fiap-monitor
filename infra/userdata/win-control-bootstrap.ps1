<powershell>
# ============================================================================
# Bootstrap the Windows control server, the only node that can reach the lab.
# The .NET worker is deployed later through SSM. It uses native WinRM/CIM for PC
# management and the AWS power API to faithfully model wake-on-LAN behavior.
# No public inbound traffic is allowed except administrator RDP.
# ============================================================================
Start-Transcript -Path C:\control-bootstrap.log -Append

# Enable the WinRM client so TrustedHosts can be configured for workgroup NTLM.
Enable-PSRemoting -Force -SkipNetworkProfileCheck

# Workgroup PCs must be listed in TrustedHosts for NTLM/Negotiate.
Set-Item WSMan:\localhost\Client\TrustedHosts -Value "10.3.22.100,10.3.22.101,10.3.22.102" -Force

# Create the directory for the self-contained .NET 8 worker delivered through SSM/S3.
New-Item -ItemType Directory -Force -Path C:\monitoria-control | Out-Null

"ready" | Set-Content -Path C:\control-bootstrap-done.txt
Stop-Transcript
</powershell>
<persist>false</persist>
