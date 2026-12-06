<#
  Zonalia · medición de hardening con HardeningKitty (Windows) · 5 dic

  Uso (PowerShell de Windows "como administrador", NO PowerShell 7):
    Set-ExecutionPolicy -Scope Process Bypass -Force
    .\medir-hardening.ps1 -Nodo N1-N4 -Paso antes      # 1) mide como está hoy
    .\medir-hardening.ps1 -Nodo N1-N4 -Paso aplicar    # 2) respaldo + punto de restauración + ajustes seguros
    .\medir-hardening.ps1 -Nodo N1-N4 -Paso despues    # 3) vuelve a medir con la MISMA lista
    .\medir-hardening.ps1 -Nodo N1-N4 -Paso revertir   # solo si algo falla: regresa los valores del respaldo

  Todo queda en el Escritorio, en la carpeta hardening-<Nodo>. Nada de esto va al repo
  salvo resumen.txt y los .csv/.log de antes y despues (se copian a mano).
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][ValidateSet('N1-N4', 'N3')][string]$Nodo,
    [Parameter(Mandatory = $true)][ValidateSet('antes', 'aplicar', 'despues', 'revertir')][string]$Paso
)
$ErrorActionPreference = 'Stop'

# --- Revisiones previas ---------------------------------------------------------------
$esAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $esAdmin) { throw 'Abre PowerShell con clic derecho > "Ejecutar como administrador".' }
if ($PSVersionTable.PSVersion.Major -ne 5) { throw 'Usa "Windows PowerShell" (versión 5), no PowerShell 7.' }

$version = 'v.0.9.4'
$base = Join-Path ([Environment]::GetFolderPath('Desktop')) "hardening-$Nodo"
New-Item -ItemType Directory -Force -Path $base | Out-Null
$hk = Join-Path $base "HardeningKitty-$version"

# --- Descargar HardeningKitty (solo la primera vez) -----------------------------------
if (-not (Test-Path (Join-Path $hk 'HardeningKitty.psm1'))) {
    $zip = Join-Path $base 'hardeningkitty.zip'
    Write-Host "Descargando HardeningKitty $version de github.com/scipag ..."
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -UseBasicParsing -Uri "https://github.com/scipag/HardeningKitty/archive/refs/tags/$version.zip" -OutFile $zip
    Expand-Archive -Path $zip -DestinationPath $base -Force
    Remove-Item $zip
    Get-ChildItem -Recurse $hk | Unblock-File
}
Import-Module (Join-Path $hk 'HardeningKitty.psm1') -Force

# Lista oficial completa (418 revisiones de equipo): con ESTA se mide antes y después.
$listaOficial = Join-Path $hk 'lists\finding_list_0x6d69636b_machine.csv'

# Lista de ajustes que se APLICAN: solo los que no rompen Docker, Tailscale, el SSH del
# nodo ni el uso personal de la laptop. Se sacan de la lista oficial por su ID.
$idsSeguros = @(
    1000                     # SMBv1 apagado
    (1400..1435)             # Firewall de Windows encendido en los 3 perfiles, entrada bloqueada por omisión, bitácora de paquetes
    (1500..1525)             # Auditoría avanzada (inicios de sesión, cambios de políticas, procesos)
    1601, 1602, 1830         # Sin LLMNR, sin NetBIOS por DNS, sin invitados inseguros en SMB
    1831, 1832, 1833, 1834, 1835, 1837, 1838, 1839, 1840, 1841  # SMB: auditar y limitar intentos
    (2108..2116)             # Bitácora de PowerShell
    2201, 2202, 2203         # Auditoría de lsass, NetBT, WDigest sin contraseñas en memoria
    (2204..2209)             # MSS: DLL seguras, sin source routing ni redirecciones ICMP, SEHOP
    2213, 2214, 2215, 2216   # SMBv1 cliente/servidor apagado, relleno de certificados
) | ForEach-Object { $_ }
$listaZonalia = Join-Path $base 'lista-zonalia.csv'
$respaldo = Join-Path $base 'respaldo-antes-de-aplicar.csv'

function Medir([string]$nombre) {
    $log = Join-Path $base "$nombre.log"
    $csv = Join-Path $base "$nombre.csv"
    Remove-Item $log, $csv -ErrorAction SilentlyContinue
    Invoke-HardeningKitty -Mode Audit -FileFindingList $listaOficial -Log -LogFile $log -Report -ReportFile $csv -SkipLanguageWarning -SkipUserInformation | Out-Null
    $linea = Select-String -Path $log -Pattern 'Your HardeningKitty score is' | Select-Object -Last 1
    $texto = "$(Get-Date -Format 'yyyy-MM-dd HH:mm') · $env:COMPUTERNAME · $Nodo · $nombre · $($linea.Line)"
    Add-Content -Path (Join-Path $base 'resumen.txt') -Value $texto -Encoding UTF8
    Write-Host "`n$texto`n" -ForegroundColor Green
}

switch ($Paso) {
    'antes' { Medir 'antes' }

    'aplicar' {
        if (-not (Test-Path (Join-Path $base 'antes.log'))) { throw 'Primero corre el paso "antes".' }
        Import-Csv $listaOficial | Where-Object { $idsSeguros -contains [int]$_.ID } | Export-Csv $listaZonalia -NoTypeInformation -Encoding UTF8
        $n = (Import-Csv $listaZonalia).Count
        Write-Host "Ajustes que se aplicarán: $n de 418."

        # 1) Respaldo de los valores actuales de esos mismos ajustes (sirve para revertir).
        Invoke-HardeningKitty -Mode Config -Backup -BackupFile $respaldo -FileFindingList $listaZonalia -SkipLanguageWarning | Out-Null
        if (-not (Test-Path $respaldo)) { throw 'No se creó el respaldo; no se aplica nada.' }

        # 2) Punto de restauración de Windows (si Windows lo rechaza, se sigue con el respaldo).
        try {
            New-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' -Name SystemRestorePointCreationFrequency -Value 0 -PropertyType DWord -Force | Out-Null
            Enable-ComputerRestore -Drive "$env:SystemDrive\"
            Checkpoint-Computer -Description 'Zonalia antes de HardeningKitty' -RestorePointType MODIFY_SETTINGS
            Write-Host 'Punto de restauración creado.'
        } catch {
            Write-Warning "No se pudo crear el punto de restauración ($($_.Exception.Message)). Queda el respaldo $respaldo."
        }

        # 3) Aplicar solo la lista de Zonalia.
        Invoke-HardeningKitty -Mode HailMary -FileFindingList $listaZonalia -AllowCustomList -SkipRestorePoint -Log -LogFile (Join-Path $base 'aplicar.log') -Report -ReportFile (Join-Path $base 'aplicar.csv') -SkipLanguageWarning | Out-Null
        Add-Content -Path (Join-Path $base 'resumen.txt') -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm') · $Nodo · aplicar · $n ajustes de la lista oficial (IDs en lista-zonalia.csv)" -Encoding UTF8
        Write-Host "`nListo. Reinicia la laptop y después corre el paso 'despues'." -ForegroundColor Green
    }

    'despues' { Medir 'despues' }

    'revertir' {
        if (-not (Test-Path $respaldo)) { throw "No existe $respaldo." }
        Invoke-HardeningKitty -Mode HailMary -FileFindingList $respaldo -AllowCustomList -SkipRestorePoint -Log -LogFile (Join-Path $base 'revertir.log') -SkipLanguageWarning | Out-Null
        Write-Host 'Valores anteriores restaurados. Reinicia la laptop.' -ForegroundColor Yellow
    }
}
