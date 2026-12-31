# Paso 4: grupos, usuarios desde CSV, carpetas compartidas y delegacion a soporte.
# Se puede correr mas de una vez: no duplica lo que ya existe.
param([string]$Csv = (Join-Path $PSScriptRoot 'usuarios.csv'), [securestring]$Clave)
$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
if (-not (Test-Path $Csv)) { $Csv = Join-Path $PSScriptRoot '..\datos\usuarios.csv' }
$dominio = Get-ADDomain
$empresa = "OU=SurInsumos,$($dominio.DistinguishedName)"
$ouGrupos = "OU=Grupos,$empresa"
$areas   = 'Administracion', 'Ventas', 'Deposito', 'Sistemas'

function Asegurar-Grupo($Nombre, $Alcance, $Detalle) {
    if (-not (Get-ADGroup -Filter "Name -eq '$Nombre'")) {
        New-ADGroup -Name $Nombre -GroupScope $Alcance -GroupCategory Security -Path $ouGrupos -Description $Detalle
    }
}
# Usuario -> grupo global del area (GG) -> grupo local con el permiso (DL) -> carpeta
foreach ($a in $areas) {
    Asegurar-Grupo "GG_$a" Global "Personas del area $a"
    Asegurar-Grupo "DL_${a}_RW" DomainLocal "Lectura y escritura en la carpeta $a"
    Add-ADGroupMember "DL_${a}_RW" -Members "GG_$a"
}
Asegurar-Grupo 'GG_Soporte_N1' Global 'Resetea claves y desbloquea cuentas, sin ser administrador'

# Usuarios
foreach ($u in Import-Csv $Csv) {
    if (-not (Get-ADUser -Filter "SamAccountName -eq '$($u.Usuario)'")) {
        if (-not $clave) { $clave = Read-Host 'Clave inicial para los usuarios de prueba (10 o mas caracteres)' -AsSecureString }
        New-ADUser -Name "$($u.Nombre) $($u.Apellido)" -GivenName $u.Nombre -Surname $u.Apellido `
            -SamAccountName $u.Usuario -UserPrincipalName "$($u.Usuario)@$($dominio.DNSRoot)" `
            -DisplayName "$($u.Nombre) $($u.Apellido)" -Department $u.Area -Title $u.Puesto `
            -Path "OU=$($u.Area),OU=Usuarios,$empresa" -ScriptPath 'mapear.bat' `
            -AccountPassword $clave -ChangePasswordAtLogon $true -Enabled $true
    }
    Add-ADGroupMember "GG_$($u.Area)" -Members $u.Usuario
    if ($u.Puesto -eq 'Soporte N1') { Add-ADGroupMember 'GG_Soporte_N1' -Members $u.Usuario }
}

# Carpetas: cada area entra solo a la suya. Se usan SID porque los nombres cambian con el idioma.
$raiz = 'C:\Compartidos'
$sid  = @{ Sistema = 'S-1-5-18'; Admins = 'S-1-5-32-544'; Autenticados = 'S-1-5-11' }
function Regla($Sid, $Permiso, $Herencia) {
    New-Object System.Security.AccessControl.FileSystemAccessRule(
        (New-Object System.Security.Principal.SecurityIdentifier($Sid)), $Permiso, $Herencia, 'None', 'Allow')
}
function Aplicar-Permisos($Ruta, $Reglas) {
    New-Item -ItemType Directory -Path $Ruta -Force | Out-Null
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($r in $Reglas) { $acl.AddAccessRule($r) }
    Set-Acl -Path $Ruta -AclObject $acl
}
$todo = 'ContainerInherit,ObjectInherit'
$fijas = @((Regla $sid.Sistema 'FullControl' $todo), (Regla $sid.Admins 'FullControl' $todo))
Aplicar-Permisos $raiz ($fijas + (Regla $sid.Autenticados 'ReadAndExecute' 'None'))
foreach ($a in $areas) {
    $dl = (Get-ADGroup "DL_${a}_RW").SID.Value
    Aplicar-Permisos "$raiz\$a" ($fijas + (Regla $dl 'Modify' $todo))
}
if (-not (Get-SmbShare -Name Compartidos -ErrorAction SilentlyContinue)) {
    $aut = (New-Object System.Security.Principal.SecurityIdentifier($sid.Autenticados)).Translate([System.Security.Principal.NTAccount]).Value
    $adm = (New-Object System.Security.Principal.SecurityIdentifier($sid.Admins)).Translate([System.Security.Principal.NTAccount]).Value
    New-SmbShare -Name Compartidos -Path $raiz -ChangeAccess $aut -FullAccess $adm -FolderEnumerationMode AccessBased | Out-Null
}

# Unidad S: al iniciar sesion
$netlogon = "$env:SystemRoot\SYSVOL\sysvol\$($dominio.DNSRoot)\scripts"
Set-Content -Path "$netlogon\mapear.bat" -Encoding Ascii -Value "@echo off`r`nnet use S: \\DC01\Compartidos /persistent:no"

# Delegacion: soporte resetea claves y desbloquea, solo dentro de la OU Usuarios
if (-not (Get-PSDrive AD -ErrorAction SilentlyContinue)) {
    New-PSDrive -Name AD -PSProvider ActiveDirectory -Root '' -Server $dominio.PDCEmulator | Out-Null
}
$ruta    = "AD:\OU=Usuarios,$empresa"
$soporte = (Get-ADGroup GG_Soporte_N1).SID
$usuario = [guid]'bf967aba-0de6-11d0-a285-00aa003049e2'   # clase user
$reset   = [guid]'00299570-246d-11d0-a768-00aa006e0529'   # Reset Password
$campos  = [guid]'bf967a0a-0de6-11d0-a285-00aa003049e2',  # pwdLastSet
           [guid]'28630ebf-41d5-11d1-a9c1-0000f80367c1'   # lockoutTime
$acl = Get-Acl $ruta
$acl.AddAccessRule((New-Object System.DirectoryServices.ActiveDirectoryAccessRule($soporte, 'ExtendedRight', 'Allow', $reset, 'Descendents', $usuario)))
foreach ($c in $campos) {
    $acl.AddAccessRule((New-Object System.DirectoryServices.ActiveDirectoryAccessRule($soporte, 'ReadProperty,WriteProperty', 'Allow', $c, 'Descendents', $usuario)))
}
Set-Acl -Path $ruta -AclObject $acl

Write-Host "Paso 4 listo: $((Get-ADUser -Filter * -SearchBase "OU=Usuarios,$empresa").Count) usuarios cargados."
