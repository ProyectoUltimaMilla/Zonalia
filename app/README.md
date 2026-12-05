# app

Aplicación Flutter para Android, web y Windows de escritorio (lineamientos IV-c). Responsable principal: Jesús.

- Se crea en el issue #14 (esqueleto). Las pantallas llegan en #23, #35, #38, #40, #42 y #43; la persistencia local en #41; las compilaciones en #46.
- Las pruebas de widgets van en `app/test/`.
- La decisión de manejo de estado se documenta en `docs/decisiones/` (ADR-006).

## Cómo correrla

```powershell
cd app
flutter pub get
flutter analyze
flutter test
flutter run -d chrome
```

La app habla con la API por HTTPS (Nginx, #26). Por omisión usa `https://localhost`; en el teléfono o en otra laptop se le pasa la IP fija de N1 en Tailscale:

```powershell
flutter run -d <tu-telefono> --dart-define=API_URL=https://100.64.0.1
```

## Confiar en la CA interna

El certificado de la API lo firma la CA del equipo (`infra/tls/certs/ca.crt`), así que cada dispositivo tiene que confiar en ella una vez:

- **Windows (escritorio y Chrome):** `certutil -user -addstore Root infra\tls\certs\ca.crt`
- **Android:** copia `ca.crt` al teléfono y abre *Ajustes > Seguridad > Más ajustes > Instalar certificado > Certificado de CA*. `android/app/src/main/res/xml/network_security_config.xml` le dice a la app que confíe en los certificados instalados así.
- **macOS:** abre `ca.crt` con Acceso a Llaveros y márcalo como *Confiar siempre*.

## Pantallas del repartidor (#35)

| Pantalla | Archivo | Qué hace |
| --- | --- | --- |
| Mis entregas | `lib/ui/pantallas/pantalla_repartidor.dart` | Ruta de hoy en orden, avance, botón *Iniciar ruta*, mensaje claro sin red |
| Detalle | `lib/ui/pantallas/pantalla_parada.dart` | Destinatario, dirección, teléfono y los botones *Confirmar entrega* y *No se pudo entregar* |
| Confirmación | `lib/ui/pantallas/pantalla_confirmar.dart` | Foto (cámara en Android, archivo en web y Windows), ubicación con captura manual si no hay permiso, motivo si falló |

Cada confirmación lleva una clave de idempotencia (`lib/core/clave.dart`) que se crea al abrir la pantalla: si se corta la red y el repartidor vuelve a tocar *Enviar*, la API la guarda una sola vez.

## Usuarios y repartidores (#38)

Solo el administrador ve la sección **Usuarios** (`lib/ui/pantallas/pantalla_usuarios.dart`): lista con búsqueda y filtro por rol, alta y edición en `formulario_usuario.dart`. El formulario revisa las mismas reglas que la API (#28) antes de enviar, pide confirmación para dar de alta y para dar de baja, y nunca borra a nadie: la baja es `activo = false`.

## Persistencia local y cola de confirmaciones (#41)

Como decidió el ADR-006: `sqflite` en Android y Windows (en Windows con `sqflite_common_ffi`) y `shared_preferences` en web, detrás de la misma interfaz `AlmacenLocal` (`lib/core/local/`). `almacen.dart` elige la versión al compilar: en web no existe `dart:io`.

| Qué se guarda | Tabla (sqflite) | Cuándo se borra |
| --- | --- | --- |
| Sesión (token y rol) | `sesion` | Al cerrar sesión |
| Ruta del día (lo que manda `GET /mi-ruta`) | `ruta` | Al cerrar sesión, o se reemplaza con la de la API |
| Confirmaciones por enviar, con su foto | `pendiente` (la clave de idempotencia es la llave) | Cuando la API la recibe |

Cómo funciona la cola (`lib/estado/cola_confirmaciones.dart`):

1. Al tocar **Enviar**, la confirmación se guarda **primero** en el teléfono y después se manda. Si la app se cierra o se corta la señal a la mitad, no se pierde.
2. Sin conexión (o si el servidor falla con 5xx) se queda en la cola y la parada ya se ve como terminada, para que el repartidor no la confirme otra vez.
3. Cada 30 segundos, al abrir la app, al actualizar y con **Enviar ahora**, la cola se manda en orden con la **misma clave**: si la API ya la tenía, responde "repetida" y no la guarda dos veces (#27).
4. Si la API la rechaza (4xx, por ejemplo el paquete ya no está en ruta), se saca de la cola y se avisa, para no trabarla.

Datos personales: la ruta guardada trae nombre, dirección y teléfono del destinatario. Solo vive en el teléfono del repartidor durante su jornada y se borra al cerrar sesión (marco legal, #17). La cola no se borra al cerrar sesión porque son entregas ya hechas.

## Manifiesto y reportes (#42)

| Sección | Archivo | Qué hace |
| --- | --- | --- |
| Manifiesto | `lib/ui/pantallas/pantalla_importar.dart` | Botón *Elegir archivo* (solo `.csv` o `.json`, con el paquete `file_picker`, que funciona en Windows, web y Android), lo sube a `POST /manifiestos` y muestra cuántos paquetes se guardaron y la lista de rechazados con su motivo. Si no se guardó nada, muestra el mensaje de la API y los rechazados igual, para corregirlos. |
| Reportes | `lib/ui/pantallas/pantalla_reportes.dart` | Las 4 gráficas del análisis (#36) desde `GET /reportes/{indicador}`. Cada una carga por su cuenta con su indicador de carga y su botón *Reintentar*; en escritorio y web van dos por fila. |

Las ven el administrador y el supervisor (la API rechaza a los demás roles con 403). Pruebas: `test/pantalla_importar_test.dart` y `test/pantalla_reportes_test.dart`.

## Mapa de entregas (#54)

Sección **Mapa** (administrador y supervisor) y botón de mapa en **Mis entregas** (repartidor), en `lib/ui/pantallas/pantalla_mapa.dart`. Pone un marcador donde se confirmó cada entrega del día (el GPS que se toma al confirmar, #27); no traza rutas. Verde = entregado, rojo = fallido. Se filtra por día y, el administrador y el supervisor, por zona. Al tocar un marcador sale la guía, la zona y la hora: **ningún dato del destinatario**.

- Datos: `GET /mapa/entregas` (`lib/core/api/servicio_mapa.dart`). La API decide qué ve cada rol: el repartidor solo recibe las suyas.
- Mapa: `flutter_map` con los mosaicos de OpenStreetMap y su atribución. En la web, la CSP de Nginx permite solo `tile.openstreetmap.org` como origen externo, y solo para imágenes.
- Funciona igual en Android, Windows y web; necesita internet para los mosaicos (el repartidor trabaja con datos móviles). Sin internet se ven los marcadores sobre fondo gris.
- Pruebas: `test/pantalla_mapa_test.dart` (los mosaicos se apagan en las pruebas con `PantallaMapa.mostrarMosaicos = false`).

## Identidad visual: logo dinámico y paleta

**Logo dinámico** (`lib/ui/marca/logo_zonalia.dart`): un solo widget, `LogoZonalia`, elige la variante según el espacio que le toca.

| Espacio | Variante | Dónde |
| --- | --- | --- |
| Chico y casi cuadrado | Solo el repartidor (`mono`) | Ícono de la app en Android y Windows, pestaña del navegador (favicon), barra del teléfono, riel lateral |
| Franja ancha y baja (3 veces más ancha que alta o más) | Solo las letras (`letras`), porque ahí el repartidor ya no se distingue | Barra superior en escritorio y web |
| Amplio (120 px de alto o más) | Logo completo | Inicio de sesión |

Sobre la barra azul o en tema oscuro usa la versión blanca. Los archivos están en `assets/marca/` (azul y blanco de cada variante, con fondo transparente).

**Paleta** (`lib/ui/tema/tema_zonalia.dart`), sacada del azul del logo:

| Color | Valor | Uso |
| --- | --- | --- |
| Azul Zonalia | `#1A3970` | Barras, botones principales, textos de marca |
| Azul profundo | `#10254D` | Barras en tema oscuro |
| Azul claro | `#DCE6F7` | Fondos de elementos seleccionados |
| Ámbar | `#F5A623` | Acento: botón flotante, sección activa, estado "en ruta" |
| Fondo | `#F5F7FB` | Fondo de las pantallas |
| Verde / rojo / gris azulado | `#2E7D32` / `#C62828` / `#607D8B` | Entregado / fallido o devuelto / pendiente, en chips, tarjetas y marcadores del mapa |

Todo sale de un solo `ThemeData` (claro y oscuro), así que Android, Windows y web se ven igual. Pruebas: `test/logo_zonalia_test.dart`.
