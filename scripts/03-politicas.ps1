# Paso 3: unidades organizativas, politica de contrasenas y GPO.
# Se puede correr mas de una vez: no duplica lo que ya existe.
$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory, GroupPolicy
$dominio = Get-ADDomain
$base    = $dominio.DistinguishedName
$empresa = "OU=SurInsumos,$base"
$areas   = 'Administracion', 'Ventas', 'Deposito', 'Sistemas'

function Asegurar-OU($Nombre, $Ruta) {
    if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$Nombre'" -SearchBase $Ruta -SearchScope OneLevel)) {
        New-ADOrganizationalUnit -Name $Nombre -Path $Ruta
    }
}
Asegurar-OU 'SurInsumos' $base
foreach ($n in 'Usuarios', 'Equipos', 'Grupos') { Asegurar-OU $n $empresa }
foreach ($a in $areas) { Asegurar-OU $a "OU=Usuarios,$empresa" }

# Las PC nuevas caen solas en la OU Equipos y toman sus GPO
redircmp "OU=Equipos,$empresa" | Out-Null

# DNS: lo que el dominio no conoce se reenvia a Internet
Set-DnsServerForwarder -IPAddress 1.1.1.1, 8.8.8.8
$registros = [ordered]@{ intranet = '10.0.2.10'; mesa = '10.0.2.20' }   # mesa = servidor de GLPI
foreach ($r in $registros.Keys) {
    if (-not (Get-DnsServerResourceRecord -ZoneName $dominio.DNSRoot -Name $r -ErrorAction SilentlyContinue)) {
        Add-DnsServerResourceRecordA -ZoneName $dominio.DNSRoot -Name $r -IPv4Address $registros[$r]
    }
}

# Contrasenas: 10 caracteres, bloqueo de 15 minutos al quinto intento fallido
Set-ADDefaultDomainPasswordPolicy -Identity $dominio.DNSRoot -MinPasswordLength 10 -ComplexityEnabled $true `
    -PasswordHistoryCount 10 -MaxPasswordAge '90.00:00:00' -LockoutThreshold 5 `
    -LockoutDuration '00:15:00' -LockoutObservationWindow '00:15:00'

function Asegurar-GPO($Nombre, $Destinos) {
    if (-not (Get-GPO -Name $Nombre -ErrorAction SilentlyContinue)) { New-GPO -Name $Nombre | Out-Null }
    foreach ($d in $Destinos) {
        if ((Get-GPInheritance -Target $d).GpoLinks.DisplayName -notcontains $Nombre) {
            New-GPLink -Name $Nombre -Target $d | Out-Null
        }
    }
}

# GPO de equipo: aviso legal, bloqueo de pantalla a los 10 minutos y sin pendrives
$g = 'SI - Seguridad de equipos'
Asegurar-GPO $g @("OU=Equipos,$empresa")
$sys = 'HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\System'
Set-GPRegistryValue -Name $g -Key $sys -ValueName legalnoticecaption -Type String -Value 'Sur Insumos' | Out-Null
Set-GPRegistryValue -Name $g -Key $sys -ValueName legalnoticetext -Type String -Value 'Equipo de uso laboral. El acceso queda registrado.' | Out-Null
Set-GPRegistryValue -Name $g -Key $sys -ValueName InactivityTimeoutSecs -Type DWord -Value 600 | Out-Null
Set-GPRegistryValue -Name $g -Key 'HKLM\Software\Policies\Microsoft\Windows\RemovableStorageDevices' -ValueName Deny_All -Type DWord -Value 1 | Out-Null

# GPO de usuario: sin Panel de control. Sistemas queda afuera a proposito.
$g = 'SI - Restricciones de usuario'
Asegurar-GPO $g ('Administracion', 'Ventas', 'Deposito' | ForEach-Object { "OU=$_,OU=Usuarios,$empresa" })
Set-GPRegistryValue -Name $g -Key 'HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer' -ValueName NoControlPanel -Type DWord -Value 1 | Out-Null

Write-Host 'Paso 3 listo: OU, politica de contrasenas y GPO.'
