# IDS Suricata (#24)

Suricata corre en N1 en modo pasivo: copia y analiza el tráfico que llega a Nginx, anota alertas y no bloquea nada. Comparte la red del contenedor de Nginx (`network_mode: service:nginx`), así ve las mismas peticiones que la API.

## Reglas

- De la comunidad: Emerging Threats Open, se descargan con `suricata-update` y se guardan en el volumen `suricata-reglas`.
- Propias: `zonalia.rules`: escaneos con sqlmap y Nmap (#24), login por HTTP sin cifrar, muchos `401` seguidos e inyección SQL en la URL (#31). Qué hace cada una: `docs/seguridad/trafico.md`.
- Desde el #26 lo que llega al 443 va cifrado y Suricata no lo puede leer. Las reglas `http` funcionan porque Suricata también ve el tramo Nginx → API (puerto 8000), que va descifrado dentro de Docker.
- `EXTERNAL_NET` se pone en `any` porque las laptops del equipo usan direcciones privadas (Tailscale, `100.64.0.0/10`); con el valor normal, Suricata no tomaría a un compañero como externo.

## Cómo se usa

En N1:

    docker compose --profile n1 up -d --build
    docker compose exec suricata suricata-update
    docker compose restart suricata

Ver las alertas:

    docker compose exec suricata tail -n 20 /var/log/suricata/fast.log

## Prueba

Desde otra laptop conectada a la VPN (con la CA instalada, ver `app/README.md`):

    curl.exe -A "sqlmap/1.8" https://100.64.0.1/health

Debe aparecer `ZONALIA escaneo con sqlmap` en `fast.log`. Probado el 29 nov en una laptop: las 6 reglas propias se disparan (ver `docs/seguridad/trafico.md`).