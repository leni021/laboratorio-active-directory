# Paso 1: IP fija, rol de Active Directory + DNS y nombre del equipo.
# Correr como Administrador. Al final reinicia.
$ErrorActionPreference = 'Stop'
Set-TimeZone 'Argentina Standard Time'
$nic = Get-NetAdapter -Physical | Where-Object Status -eq 'Up' | Select-Object -First 1
if (-not $nic) { throw 'No hay ninguna placa de red conectada.' }
Write-Host "Red: $($nic.Name) -> 10.0.2.10/24"
Set-NetIPInterface -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -Dhcp Disabled
Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Remove-NetIPAddress -Confirm:$false
Remove-NetRoute -InterfaceIndex $nic.ifIndex -DestinationPrefix '0.0.0.0/0' -Confirm:$false -ErrorAction SilentlyContinue
New-NetIPAddress -InterfaceIndex $nic.ifIndex -IPAddress 10.0.2.10 -PrefixLength 24 -DefaultGateway 10.0.2.1 | Out-Null
Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses 1.1.1.1, 8.8.8.8

Write-Host 'Instalando el rol de Active Directory y DNS...'
Install-WindowsFeature AD-Domain-Services, DNS -IncludeManagementTools | Format-List Success, RestartNeeded
if ($env:COMPUTERNAME -ne 'DC01') { Rename-Computer -NewName DC01 -Force }
Write-Host 'Paso 1 listo. Reiniciando en 5 segundos...'
Start-Sleep 5
Restart-Computer -Force
