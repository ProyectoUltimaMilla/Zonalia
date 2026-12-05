# nodo-windows.ps1
# Firewall de un nodo Windows de Zonalia (#34). Se corre en PowerShell como administrador:
#   powershell -ExecutionPolicy Bypass -File infra\firewall\nodo-windows.ps1 -Nodo N1
# La máquina que tiene dos nodos (ADR-003) los pasa separados por coma: -Nodo N1,N4
# Se puede repetir: borra las reglas de Zonalia y las vuelve a crear.
# Quitar todo y dejar Windows como estaba:
#   powershell -ExecutionPolicy Bypass -File infra\firewall\nodo-windows.ps1 -Quitar
# Solo el día de la presentación, en N2 o N3, -Demo abre el 9443 a la máquina A (100.64.0.1)
# para el agente de la demostración de fallas (#140).
# Windows ya trae sus reglas de "Redes principales" (DHCP, DNS, IPv6) y este script no las
# toca, por eso aquí no pasa lo de macOS (quedarse sin IP del módem).
param(
    # Uno de N1, N2, N3, N4, o dos separados por coma (N1,N4). Con -File, PowerShell lo
    # entrega como un solo texto, por eso se separa abajo.
    [string]$Nodo,
    [switch]$Quitar,
    [switch]$Demo
)

$ErrorActionPreference = "Stop"
# Red de Tailscale (infra/vpn/README.md): de aquí vienen las IP 100.64.0.x de los nodos.
$Vpn = "100.64.0.0/10"
$Grupo = "Zonalia"

if ($Quitar) {
    Get-NetFirewallRule -Group $Grupo -ErrorAction SilentlyContinue | Remove-NetFirewallRule
    Get-NetFirewallRule -Direction Inbound -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -like "*Docker*" } | Enable-NetFirewallRule
    Write-Host "Reglas de Zonalia quitadas y reglas de Docker activadas otra vez."
    exit 0
}
$Nodos = @($Nodo -split "," | ForEach-Object { $_.Trim().ToUpper() } | Where-Object { $_ })
if ($Nodos.Count -eq 0 -or ($Nodos | Where-Object { $_ -notin "N1", "N2", "N3", "N4" })) {
    Write-Host "Uso: nodo-windows.ps1 -Nodo N1|N2|N3|N4|N1,N4   o   nodo-windows.ps1 -Quitar"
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

# 2. Lo que todos los nodos necesitan: ping y SSH solo por Tailscale. Tailscale no necesita un
#    puerto de entrada propio (su instalador ya agrega la regla de su programa).
New-NetFirewallRule -Group $Grupo -DisplayName "Zonalia ping VPN" -Direction Inbound `
    -Protocol ICMPv4 -IcmpType 8 -RemoteAddress $Vpn -Action Allow | Out-Null
Permitir "SSH por la VPN" "TCP" "22" $Vpn

# 3. Lo propio de cada nodo (ACL por origen).
foreach ($n in $Nodos) {
    switch ($n) {
        "N1" {
            Permitir "HTTPS" "TCP" "443" "Any"        # lo único abierto al exterior
            Permitir "HTTP (redirige)" "TCP" "80" "Any"
        }
        "N2" { Permitir "PostgreSQL por la VPN" "TCP" "5432" $Vpn }
        "N3" { Permitir "PostgreSQL por la VPN" "TCP" "5432" $Vpn }
        # N4 no abre nada: MongoDB solo escucha en 127.0.0.1 y la API de N1 llega por Docker.
        "N4" { Write-Host "N4: MongoDB no se abre a la red (misma máquina que N1, ADR-003)" }
    }
    if ($Demo -and $n -in "N2", "N3") {
        Permitir "Demo de fallas desde N1" "TCP" "9443" "100.64.0.1"
    }
}

# 4. Docker Desktop crea reglas propias que permiten entrar a cualquier puerto publicado.
#    Se desactivan para que solo manden las reglas de arriba.
Get-NetFirewallRule -Direction Inbound -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName -like "*Docker*" -and $_.Group -ne $Grupo } |
    Disable-NetFirewallRule

Write-Host ""
Write-Host "Reglas de Zonalia en $($Nodos -join ' y ') :"
Get-NetFirewallRule -Group $Grupo | Format-Table DisplayName, Enabled, Action -AutoSize
