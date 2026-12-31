# Paso 7: deja el servidor listo para que GLPI use los usuarios del dominio.
# Windows Server 2025 rechaza LDAP sin firmar, asi que la conexion va por LDAPS (636) con certificado.
param([securestring]$Clave)
$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
$dominio = Get-ADDomain
$nombre  = "dc01.$($dominio.DNSRoot)"

$cert = Get-ChildItem Cert:\LocalMachine\My | Where-Object { $_.Subject -eq "CN=$nombre" -and $_.NotAfter -gt (Get-Date) } | Select-Object -First 1
if (-not $cert) {
    $cert = New-SelfSignedCertificate -DnsName $nombre -CertStoreLocation Cert:\LocalMachine\My -NotAfter (Get-Date).AddYears(1) `
        -KeySpec KeyExchange -Provider 'Microsoft RSA SChannel Cryptographic Provider'
    Export-Certificate -Cert $cert -FilePath "$env:TEMP\dc01.cer" | Out-Null
    Import-Certificate -FilePath "$env:TEMP\dc01.cer" -CertStoreLocation Cert:\LocalMachine\Root | Out-Null
    Remove-Item "$env:TEMP\dc01.cer"
    # El directorio toma el certificado al arrancar. Reiniciar solo el servicio NTDS hace caer a Windows.
    Write-Host 'Certificado creado. DC01 se reinicia: despues hay que correr este script de nuevo.'
    Restart-Computer -Force
    Start-Sleep 300
}

# Cuenta de servicio: solo lee el directorio, no es administradora
if (-not (Get-ADUser -Filter "SamAccountName -eq 'svc_glpi'")) {
    if (-not $Clave) { $Clave = Read-Host 'Clave para la cuenta svc_glpi (10 o mas caracteres)' -AsSecureString }
    New-ADUser -Name svc_glpi -SamAccountName svc_glpi -UserPrincipalName "svc_glpi@$($dominio.DNSRoot)" `
        -Description 'GLPI: lectura del directorio' -Path $dominio.UsersContainer -Enabled $true `
        -AccountPassword $Clave
}

Start-Sleep 5
$ldaps = (Test-NetConnection $nombre -Port 636 -WarningAction SilentlyContinue).TcpTestSucceeded
Write-Host "Puerto 636 abierto: $ldaps"
Write-Host 'Huella del certificado (tiene que coincidir con la que muestra instalar-glpi.sh --dominio):'
Write-Host (($cert.Thumbprint -replace '(..)(?!$)', '$1:'))
Write-Host @"

Datos para GLPI (Configuracion > Autenticacion > Directorios LDAP):
  Servidor        ldaps://$nombre
  Puerto          636
  Filtro          (&(objectClass=user)(objectCategory=person)(!(userAccountControl:1.2.840.113556.1.4.803:=2)))
  BaseDN          OU=SurInsumos,$($dominio.DistinguishedName)
  RootDN          svc_glpi@$($dominio.DNSRoot)
  Campo de login  samaccountname
"@
