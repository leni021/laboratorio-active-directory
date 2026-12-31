# Comprueba el dominio, el DNS, los usuarios, los permisos y las GPO. No cambia nada.
Import-Module ActiveDirectory, GroupPolicy
$dominio = Get-ADDomain
$usuarios = "OU=Usuarios,OU=SurInsumos,$($dominio.DistinguishedName)"
function Prueba($Nombre, [scriptblock]$Codigo) {
    try { $ok = [bool](& $Codigo) } catch { $ok = $false }
    Write-Host ('{0,-6} {1}' -f $(if ($ok) { 'OK' } else { 'FALLA' }), $Nombre) -ForegroundColor $(if ($ok) { 'Green' } else { 'Red' })
}
Prueba 'Servicios NTDS, DNS, KDC y Netlogon' { -not (Get-Service NTDS, DNS, KDC, Netlogon | Where-Object Status -ne 'Running') }
Prueba 'El dominio resuelve por DNS'         { (Resolve-DnsName $dominio.DNSRoot -Type A -ErrorAction Stop).IPAddress -contains '10.0.2.10' }
Prueba 'Registro SRV de LDAP'                { Resolve-DnsName "_ldap._tcp.dc._msdcs.$($dominio.DNSRoot)" -Type SRV -ErrorAction Stop }
Prueba 'Salida a Internet por DNS'           { Resolve-DnsName microsoft.com -Type A -ErrorAction Stop }
Prueba '12 usuarios cargados'                { @(Get-ADUser -Filter * -SearchBase $usuarios).Count -eq 12 }
Prueba 'Bloqueo al quinto intento'           { (Get-ADDefaultDomainPasswordPolicy).LockoutThreshold -eq 5 }
Prueba '2 GPO de la empresa'                 { @(Get-GPO -All | Where-Object DisplayName -like 'SI - *').Count -eq 2 }
Prueba 'Carpeta compartida'                  { Get-SmbShare Compartidos -ErrorAction Stop }
Prueba 'Unidad S: en NETLOGON'               { Test-Path "\\$($dominio.DNSRoot)\NETLOGON\mapear.bat" }
Write-Host "`nDiagnostico de Windows (dcdiag, solo muestra errores):"
dcdiag /q
