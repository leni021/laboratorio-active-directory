# Arma el servidor completo. Pide la contrasena una sola vez y sigue solo despues de cada reinicio.
# SOLO PARA LABORATORIO: mientras corre, la clave queda en el registro para el inicio automatico.
# Al terminar la borra.
param([switch]$Seguir)
$ErrorActionPreference = 'Stop'
$dir    = 'C:\Lab\scripts'
$estado = 'C:\Lab\paso.txt'
$wl     = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
$run    = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'

if (-not $Seguir) {
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    Copy-Item "$PSScriptRoot\*" $dir -Force
    Get-ChildItem $dir | ForEach-Object { $_.IsReadOnly = $false }
    Add-Type -AssemblyName System.DirectoryServices.AccountManagement
    $pc = New-Object System.DirectoryServices.AccountManagement.PrincipalContext('Machine')
    do {
        $c = Get-Credential -UserName $env:USERNAME -Message 'Contrasena de Administrador (se pide una sola vez)'
        $texto = $c.GetNetworkCredential().Password
        $ok = $pc.ValidateCredentials($env:USERNAME, $texto)
        if (-not $ok) { Write-Host 'No coincide con la de Administrador. Proba de nuevo.' -ForegroundColor Red }
    } until ($ok)
    Set-ItemProperty $wl AutoAdminLogon '1'
    Set-ItemProperty $wl DefaultUserName $env:USERNAME
    Set-ItemProperty $wl DefaultDomainName 'DC01'
    Set-ItemProperty $wl DefaultPassword $texto
    Set-ItemProperty $run LabAD "powershell.exe -NoProfile -NoExit -ExecutionPolicy Bypass -File $dir\00-todo.ps1 -Seguir"
    Set-Content $estado 1
}

Start-Transcript 'C:\Lab\log.txt' -Append | Out-Null
$paso  = [int](Get-Content $estado)
$clave = ConvertTo-SecureString (Get-ItemProperty $wl).DefaultPassword -AsPlainText -Force
Write-Host "=== Etapa $paso de 3 ===" -ForegroundColor Cyan
try {
    switch ($paso) {
        1 {
            Set-Content $estado 2
            & "$dir\01-preparar-servidor.ps1"
        }
        2 {
            & "$dir\02-crear-dominio.ps1" -Clave $clave -SinReiniciar
            Set-ItemProperty $wl AutoAdminLogon '1'
            Set-ItemProperty $wl DefaultDomainName 'LAB'
            Set-Content $estado 3
            Restart-Computer -Force
        }
        3 {
            Write-Host 'Esperando a que Active Directory termine de arrancar...'
            for ($i = 0; $i -lt 60; $i++) {
                try { Get-ADDomain | Out-Null; Get-SmbShare NETLOGON | Out-Null; break } catch { Start-Sleep 10 }
                # Si SYSVOL no aparece solo, reiniciar la replicacion lo destraba
                if ($i -eq 5) { Restart-Service DFSR -ErrorAction SilentlyContinue }
            }
            & "$dir\03-politicas.ps1"
            & "$dir\04-cargar-empresa.ps1" -Clave $clave
            & "$dir\07-conectar-glpi.ps1" -Clave $clave
            & "$dir\06-verificar.ps1"
            Set-ItemProperty $wl AutoAdminLogon '0'
            Remove-ItemProperty $wl DefaultPassword
            Remove-ItemProperty $run LabAD
            Set-Content $estado 4
            Write-Host "`nTERMINADO. La clave ya no esta en el registro." -ForegroundColor Green
        }
        default { Write-Host 'Ya estaba terminado.' }
    }
} catch {
    if ($paso -eq 1) { Set-Content $estado 1 }
    Write-Host "ERROR en la etapa ${paso}: $_" -ForegroundColor Red
    Write-Host $_.ScriptStackTrace
} finally { Stop-Transcript | Out-Null }
