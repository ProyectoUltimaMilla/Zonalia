#!/bin/sh
# nodo-macos.sh
# Firewall de un nodo macOS de Zonalia (#34), con pf (el firewall de paquetes de macOS).
#
# Uso:
#   sudo sh infra/firewall/nodo-macos.sh N2       aplica las reglas del nodo (N1, N2, N3, N4 o N1N4)
#   sudo sh infra/firewall/nodo-macos.sh quitar   quita las reglas y deja la Mac como estaba
#   sudo ZONALIA_DEMO=1 sh infra/firewall/nodo-macos.sh N2
#        además abre el 9443 solo para la máquina A (100.64.0.1): agente de la demostración
#        de fallas (#140), solo el día de la presentación
#
# Las reglas viven en el ancla "com.apple/zonalia": el /etc/pf.conf de macOS ya incluye todas
# las anclas com.apple/*, así que no se edita ningún archivo del sistema. Un reinicio las quita.
#
# Al aplicar, el script pide una IP nueva al módem (DHCP) y prueba que haya internet. Si no
# lo hay, quita las reglas solo. Así una regla mal puesta no deja la Mac sin red horas después,
# cuando vence la IP (lo que pasó el 29 nov: sin la regla de DHCP, la Mac se quedó con una
# IP 169.254.x.x, la que macOS se pone sola cuando el módem no le contesta).
set -eu

TOKEN_PF=/var/tmp/zonalia-pf.token
# Red de Tailscale (infra/vpn/README.md): de aquí vienen las IP 100.64.0.x de los nodos.
TAILSCALE=100.64.0.0/10

# Interfaz del Wi-Fi (en una MacBook casi siempre es en0).
interfaz_wifi() {
    networksetup -listallhardwareports | awk '/Hardware Port: (Wi-Fi|AirPort)/ { getline; print $2; exit }'
}

# Pide una IP nueva al módem y espera hasta 20 s a que llegue. Regresa 0 si hay IP buena.
renovar_ip() {
    dispositivo=$(interfaz_wifi)
    [ -n "$dispositivo" ] || dispositivo=en0
    ipconfig set "$dispositivo" DHCP
    i=0
    while [ $i -lt 20 ]; do
        ip=$(ipconfig getifaddr "$dispositivo" 2>/dev/null || true)
        case "$ip" in
            "" | 169.254.*) ;;
            *) echo "IP de $dispositivo: $ip"; return 0 ;;
        esac
        sleep 1
        i=$((i + 1))
    done
    echo "Sin IP del módem en $dispositivo (${ip:-ninguna})" >&2
    return 1
}

quitar() {
    pfctl -a com.apple/zonalia -F all 2>/dev/null || true
    if [ -f "$TOKEN_PF" ]; then
        # Suelta solo la activación de pf que hizo este script; si macOS u otro programa
        # (por ejemplo, Compartir Internet) usa pf, sigue funcionando.
        pfctl -X "$(cat "$TOKEN_PF")" 2>/dev/null || true
        rm -f "$TOKEN_PF"
    fi
    renovar_ip || true
    echo "Reglas de Zonalia quitadas. Si sigue sin internet, apaga y prende el Wi-Fi o reinicia."
}

NODO="${1:-}"
case "$NODO" in
    quitar) quitar; exit 0 ;;
    # N4 no abre nada: MongoDB solo escucha en 127.0.0.1 y la API de N1 llega por Docker (ADR-003).
    N1|N1N4) PROPIOS="pass in quick proto tcp to any port { 80 443 }" ;;
    N2|N3) PROPIOS="pass in quick proto tcp from $TAILSCALE to any port 5432"
        if [ "${ZONALIA_DEMO:-0}" = "1" ]; then
            PROPIOS="$PROPIOS
pass in quick proto tcp from 100.64.0.1 to any port 9443"
        fi ;;
    N4) PROPIOS="" ;;
    *) echo "Uso: sudo sh $0 N1|N2|N3|N4|N1N4|quitar" >&2; exit 1 ;;
esac

REGLAS=$(cat <<REGLAS
# Por omisión se bloquea lo que entra; lo que sale se permite y pf deja pasar sus respuestas
# (por eso DNS y las páginas web funcionan sin una regla propia).
block in log all
pass out all keep state
pass in quick on lo0 all
# Lo que la red de la casa necesita para darle IP a la Mac. La respuesta del módem (DHCP)
# no es "respuesta" para pf, porque la Mac preguntó a 255.255.255.255 y contesta el módem.
pass in quick inet proto udp from any port 67 to any port 68
pass in quick inet6 proto udp from any port 547 to any port 546
# IPv6 no funciona sin ICMPv6 (descubrir el router y a los vecinos).
pass in quick inet6 proto icmp6 all
# Lo que llega por Tailscale. Tailscale no necesita un puerto de entrada: conecta hacia afuera
# y pf deja pasar sus respuestas (keep state).
pass in quick inet proto icmp from $TAILSCALE icmp-type echoreq
pass in quick proto tcp from $TAILSCALE to any port 22
$PROPIOS
REGLAS
)

# Primero se revisa la sintaxis sin cargar nada (-n).
echo "$REGLAS" | pfctl -n -a com.apple/zonalia -f -

pfctl -f /etc/pf.conf 2>/dev/null
echo "$REGLAS" | pfctl -a com.apple/zonalia -f -
if [ ! -f "$TOKEN_PF" ]; then
    pfctl -E 2>&1 | sed -n 's/^Token : //p' > "$TOKEN_PF"
fi

# Prueba de que la Mac sigue con red: IP nueva del módem y una página por HTTPS.
if ! renovar_ip || ! curl -sS -m 8 -o /dev/null https://github.com; then
    echo "OJO: con las reglas la Mac se quedó sin red. Se quitan solas." >&2
    quitar
    exit 1
fi

# Firewall de aplicaciones de macOS en modo invisible (no responde a escaneos).
/usr/libexec/ApplicationFirewall/socketfilterfw --setglobalstate on
/usr/libexec/ApplicationFirewall/socketfilterfw --setstealthmode on
echo "Reglas de Zonalia en $NODO (la Mac sigue con internet):"
pfctl -a com.apple/zonalia -sr
