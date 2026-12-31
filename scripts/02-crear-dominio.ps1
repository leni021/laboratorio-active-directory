# Paso 2: crea el bosque y el dominio lab.internal.
# Pide en pantalla la clave de recuperacion (DSRM). No queda guardada en ningun archivo.
param([securestring]$Clave, [switch]$SinReiniciar)
$ErrorActionPreference = 'Stop'
if ($env:COMPUTERNAME -ne 'DC01') { throw 'Primero hay que correr 01-preparar-servidor.ps1' }
Import-Module ADDSDeployment
if (-not $Clave) { $Clave = Read-Host 'Clave de recuperacion del dominio (DSRM)' -AsSecureString }
Install-ADDSForest -DomainName 'lab.internal' -DomainNetbiosName 'LAB' -InstallDns -Force `
    -SafeModeAdministratorPassword $Clave -NoRebootOnCompletion:$SinReiniciar
