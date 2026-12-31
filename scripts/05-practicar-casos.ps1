# Simula reclamos de usuarios para practicar.
#   .\05-practicar-casos.ps1                caso al azar
#   .\05-practicar-casos.ps1 -Caso 3        un caso puntual
#   .\05-practicar-casos.ps1 -Comprobar     revisa si quedo resuelto
param([ValidateRange(0, 6)][int]$Caso = 0, [switch]$Comprobar)
$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
$zona   = (Get-ADDomain).DNSRoot
$estado = 'C:\Lab\caso-actual.txt'

if ($Comprobar) {
    if (-not (Test-Path $estado)) { throw 'No hay ningun caso abierto.' }
    $n = [int](Get-Content $estado)
    $ok = switch ($n) {
        1 { -not (Get-ADUser paula.medina -Properties LockedOut).LockedOut }
        2 { (Get-ADUser martin.sosa).Enabled }
        3 { (Get-ADGroupMember GG_Ventas).SamAccountName -contains 'nicolas.rojas' }
        4 { $f = (Get-ADUser rocio.molina -Properties AccountExpirationDate).AccountExpirationDate; (-not $f) -or ($f -gt (Get-Date)) }
        5 { (Get-ADUser lucia.ferreyra -Properties ScriptPath).ScriptPath -eq 'mapear.bat' }
        6 { $ips = @((Get-DnsServerResourceRecord -ZoneName $zona -Name intranet -RRType A -ErrorAction SilentlyContinue).RecordData.IPv4Address.IPAddressToString)
            ($ips.Count -eq 1) -and ($ips[0] -eq '10.0.2.10') }
    }
    if ($ok) { Remove-Item $estado; Write-Host "Caso $n resuelto. Ahora documentalo en tickets." -ForegroundColor Green }
    else { Write-Host "El caso $n sigue sin resolver." -ForegroundColor Red }
    return
}

if (Test-Path $estado) { throw 'Ya hay un caso abierto. Resolvelo y corre -Comprobar.' }
if ($Caso -eq 0) { $Caso = Get-Random -Minimum 1 -Maximum 7 }
switch ($Caso) {
    1 {
        Add-Type -AssemblyName System.DirectoryServices.AccountManagement
        $ctx = New-Object System.DirectoryServices.AccountManagement.PrincipalContext('Domain', $zona)
        1..6 | ForEach-Object { [void]$ctx.ValidateCredentials('paula.medina', "incorrecta-$_") }
        $t = 'Paula Medina (Ventas): "Volvi de almorzar y no me deja entrar a la PC. Mi clave es la de siempre."'
    }
    2 { Disable-ADAccount martin.sosa
        $t = 'Martin Sosa (Administracion): "Volvi hoy de la licencia y no puedo iniciar sesion."' }
    3 { Remove-ADGroupMember GG_Ventas -Members nicolas.rojas -Confirm:$false
        $t = 'Nicolas Rojas (Ventas): "Entro a la PC sin problema, pero ya no veo la carpeta de Ventas."' }
    4 { Set-ADAccountExpiration rocio.molina -DateTime (Get-Date).AddDays(-1)
        $t = 'Rocio Molina (Deposito): "Me renovaron el contrato, pero desde hoy no puedo entrar."' }
    5 { Set-ADUser lucia.ferreyra -Clear scriptPath
        $t = 'Lucia Ferreyra (Administracion): "Me desaparecio la unidad S:. A mis companeros les aparece."' }
    6 { Get-DnsServerResourceRecord -ZoneName $zona -Name intranet -RRType A -ErrorAction SilentlyContinue |
            Remove-DnsServerResourceRecord -ZoneName $zona -Force
        Add-DnsServerResourceRecordA -ZoneName $zona -Name intranet -IPv4Address 10.0.2.99
        $t = 'Diego Acosta (Ventas): "Internet anda, pero intranet.lab.internal no abre en ninguna PC."' }
}
New-Item -ItemType Directory -Path C:\Lab -Force | Out-Null
Set-Content $estado $Caso
Write-Host "`nTICKET NUEVO`n$t`n" -ForegroundColor Cyan
