# nodo-windows.ps1
# Firewall de un nodo Windows de Zonalia (#34). Se corre en PowerShell como administrador:
#   powershell -ExecutionPolicy Bypass -File infra\firewall\nodo-windows.ps1 -Nodo N1
# Se puede repetir: borra las reglas de Zonalia y las vuelve a crear.
# Quitar todo y dejar Windows como estaba:
#   powershell -ExecutionPolicy Bypass -File infra\firewall\nodo-windows.ps1 -Quitar
# Windows ya trae sus reglas de "Redes principales" (DHCP, DNS, IPv6) y este script no las
# toca, por eso aquí no pasa lo de macOS (quedarse sin IP del módem).
param(
    [ValidateSet("N1", "N2", "N3", "N4")]
    [string]$Nodo,
    [switch]$Quitar
)

$ErrorActionPreference = "Stop"
$Vpn = "10.10.0.0/24"
$Grupo = "Zonalia"

if ($Quitar) {
    Get-NetFirewallRule -Group $Grupo -ErrorAction SilentlyContinue | Remove-NetFirewallRule
    Get-NetFirewallRule -Direction Inbound -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -like "*Docker*" } | Enable-NetFirewallRule
    Write-Host "Reglas de Zonalia quitadas y reglas de Docker activadas otra vez."
    exit 0
}
if (-not $Nodo) {
    Write-Host "Uso: nodo-windows.ps1 -Nodo N1|N2|N3|N4   o   nodo-windows.ps1 -Quitar"
    exit 1
}

# 1. Por omisión se bloquea todo lo que entra y se permite lo que sale, en los tres perfiles.
Set-NetFirewallProfile -Profile Domain, Private, Public -Enabled True `
    -DefaultInboundAction Block -DefaultOutboundAction Allow -LogBlocked True `
    -LogFileName "%SystemRoot%\System32\LogFiles\Firewall\zonalia.log"

Get-NetFirewallRule -Group $Grupo -ErrorAction SilentlyContinue | Remove-NetFirewallRule

function Permitir([string]$Nombre, [string]$Protocolo, [string]$Puerto, [string]$Origen) {
    New-NetFirewallRule -Group $Grupo -DisplayName "Zonalia $Nombre" -Direction Inbound `
        -Protocol $Protocolo -LocalPort $Puerto -RemoteAddress $Origen -Action Allow | Out-Null
    Write-Host "Permitido: $Nombre ($Protocolo $Puerto desde $Origen)"
}

# 2. Lo que todos los nodos necesitan: el túnel de la VPN, ping y SSH solo por la VPN.
Permitir "WireGuard" "UDP" "51820" "Any"
New-NetFirewallRule -Group $Grupo -DisplayName "Zonalia ping VPN" -Direction Inbound `
    -Protocol ICMPv4 -IcmpType 8 -RemoteAddress $Vpn -Action Allow | Out-Null
Permitir "SSH por la VPN" "TCP" "22" $Vpn

# 3. Lo propio de cada nodo (ACL por origen).
switch ($Nodo) {
    "N1" {
        Permitir "HTTPS" "TCP" "443" "Any"        # lo único abierto al exterior
        Permitir "HTTP (redirige)" "TCP" "80" "Any"
    }
    "N2" { Permitir "PostgreSQL por la VPN" "TCP" "5432" $Vpn }
    "N3" { Permitir "PostgreSQL por la VPN" "TCP" "5432" $Vpn }
    "N4" { Permitir "MongoDB por la VPN" "TCP" "27017" $Vpn }
}

# 4. Docker Desktop crea reglas propias que permiten entrar a cualquier puerto publicado.
#    Se desactivan para que solo manden las reglas de arriba.
Get-NetFirewallRule -Direction Inbound -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName -like "*Docker*" -and $_.Group -ne $Grupo } |
    Disable-NetFirewallRule

Write-Host ""
Write-Host "Reglas de Zonalia en $Nodo :"
Get-NetFirewallRule -Group $Grupo | Format-Table DisplayName, Enabled, Action -AutoSize
