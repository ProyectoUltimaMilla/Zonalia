# Análisis de tráfico y bitácora de uso de red (#31)

## Qué se quería probar

Que con HTTPS (#26) la contraseña del login no se puede leer en la red, y que sin cifrar sí. Se mandó un login por HTTP al puerto 8081 de la laptop y otro por HTTPS al 8443. Dentro de Docker, Nginx recibió esas peticiones en los puertos 80 y 443, respectivamente.

## Cómo se capturó

La prueba se hizo en Windows con Docker Desktop, en el entorno local de N1, con Suricata 7.0.17 y `tcpdump` 4.99.0. El contenedor de Suricata ya trae `tcpdump` y comparte la red de Nginx (#24), así que el filtro usa los puertos internos 80 y 443. Desde la raíz del repo, en N1:

```powershell
docker compose exec suricata tcpdump -i eth0 -w /var/log/suricata/login.pcap "tcp port 80 or tcp port 443"
```

En otra terminal se mandó un login por cada puerto externo, con un usuario de demostración y contraseñas inventadas para la prueba:

```powershell
curl.exe -s -H "Content-Type: application/json" -d '{\"nombre_usuario\":\"supervisor1\",\"contrasena\":\"ClaveDePrueba1\"}' http://localhost:8081/auth/login
curl.exe -s --cacert infra/tls/certs/ca.crt -H "Content-Type: application/json" -d '{\"nombre_usuario\":\"supervisor1\",\"contrasena\":\"ClaveDePrueba2\"}' https://localhost:8443/auth/login
```

Después se detuvo `tcpdump` con Ctrl+C. En `eth0` se capturaron 31 paquetes, el filtro recibió 31 y el kernel descartó 0. Se copió la captura a la laptop:

```powershell
docker compose cp suricata:/var/log/suricata/login.pcap docs/evidencias/issue-31/login.pcap
```

El archivo [login.pcap](../evidencias/issue-31/login.pcap) quedó de 6606 bytes. Hugo completó el análisis en Wireshark.

## Lo que se ve

**HTTP (8081 en la laptop, 80 en Nginx).** En Wireshark, con el filtro `http` y *Seguir > Flujo HTTP*, el cuerpo de la petición se lee completo, contraseña incluida. Cuando Nginx responde `301` para mandar al cliente a HTTPS, la contraseña ya viajó en claro.

![Login por HTTP: la contraseña se lee en claro](../evidencias/issue-31/2026-11-29_issue-31_n1_loogin-http-en-claro.png)

**HTTPS (8443 en la laptop, 443 en Nginx).** Con el filtro `tls` solo aparecen el saludo TLS (`Client Hello`, `Server Hello`) y paquetes `Application Data`. El saludo muestra que se negoció TLS 1.3 y el contenido del login queda cifrado.

![Login por HTTPS: solo se ve tráfico TLS cifrado](../evidencias/issue-31/2026-11-29_issue-31_n1_login-https-cifrado.png)

Una búsqueda de la cadena `ClaveDePrueba2` en la captura (*Editar > Buscar paquete > Cadena*) no encuentra nada; `ClaveDePrueba1` sí aparece.

## Reglas propias de Suricata

Suricata procesó 69,611 reglas de la comunidad y quedaron habilitadas 53,634. En el puerto 443 ve el tráfico TLS. Entre Nginx y la API (puerto interno 8000) la petición viaja descifrada, así que ahí puede leer la URL, el User-Agent y el código de respuesta. La regla de login por HTTP de `infra/ids/zonalia.rules` mira el puerto 80.

Las seis reglas propias se activaron una vez por SID en `fast.log` durante la jornada del 29 de noviembre de 2026 en horario local. En el contenedor esas alertas quedaron registradas el 30 de noviembre de 2026 (UTC). La tabla recoge solo esa jornada.

| SID | Revisión | Alerta | Qué la dispara | Hora UTC |
| --- | --- | --- | --- | --- |
| 9000001 | 2 | Escaneo con sqlmap | User-Agent `sqlmap` | 05:40:28 |
| 9000002 | 2 | Escaneo con Nmap | User-Agent `Nmap` | 05:40:34 |
| 9000003 | 1 | Login por HTTP sin cifrar | `POST /auth/login` al puerto 80 | 05:29:26 |
| 9000004 | 1 | Posible fuerza bruta | 10 respuestas `401` en 60 segundos | 05:43:49 |
| 9000005 | 1 | Patrón `UNION SELECT` | `union` y `select` en la URL | 05:43:56 |
| 9000006 | 1 | Patrón `OR 1=1` | El patrón o sus variantes en la URL | 05:44:03 |

Los 12 intentos de login con contraseña equivocada devolvieron HTTP `401`. Las dos alertas de posible inyección SQL registran coincidencias de patrones en las peticiones. Para confirmar una explotación exitosa haría falta evidencia adicional del efecto en la API o en la base de datos.

**Límite conocido:** en el tramo Nginx → API, el origen de todas las peticiones es Nginx. La alerta 9000004 cuenta los `401` de todos los clientes juntos, no por cliente; la IP real de cada cliente queda en la bitácora de accesos (#16) y en la cabecera `X-Real-IP`.

![Alertas de Suricata durante la prueba](../evidencias/issue-31/2026-11-29_issue-31_n1_suricata-alertas.png.png)

## Bitácora de uso de red

| Fuente | Qué registra | Dónde se ve |
| --- | --- | --- |
| Bitácora de accesos de la API (#16) | Cada petición: quién, qué ruta, código, IP real y duración; los logins fallidos con el usuario que se intentó | `BITACORA_ACCESOS_RUTA` o la salida de `docker compose logs api` |
| Suricata `fast.log` | Las alertas de la tabla de arriba y las de la comunidad (Emerging Threats) | `docker compose exec suricata tail -n 50 /var/log/suricata/fast.log` |
| Suricata `eve.json` | Cada conexión HTTP y TLS en JSON (versión de TLS, User-Agent, código) | `docker compose exec suricata tail -n 50 /var/log/suricata/eve.json` |
| Nginx | Las peticiones que llegaron a los puertos internos 80 y 443 | `docker compose logs nginx` |

## CONCLUSION
En Zonalia utilizamos tcpdump y Wireshark para capturar y analizar el tráfico de red, comprobando que HTTP transmite las credenciales en texto claro, mientras que HTTPS las protege mediante el cifrado TLS, garantizando su confidencialidad en tránsito. La redirección a HTTPS no protege los datos enviados previamente por HTTP. Por otro lado, Suricata funciona como un IDS pasivo que inspecciona el tráfico descifrado entre Nginx y la API, permitiendo detectar patrones de inyección SQL, herramientas de escaneo e intentos de fuerza bruta. Durante las pruebas se activaron correctamente las seis reglas de detección. Una mejora futura sería relacionar las alertas con la IP real de cada cliente mediante la bitácora de accesos, para identificar con mayor precisión el origen de las actividades sospechosas.