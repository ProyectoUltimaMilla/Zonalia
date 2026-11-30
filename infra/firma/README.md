# infra/firma

Aquí vive, **solo en la laptop de N1**, la llave privada Ed25519 con la que la API firma la evidencia de cada entrega (#27). El archivo `firma.pem` nunca se sube: `.gitignore` ignora todos los `*.pem`.

## Cómo se crea (una vez, en N1)

```bash
cd servicios
python -m zonalia.api.firma ../infra/firma/firma.pem
```

El comando la deja con permisos `600` (solo tu usuario la lee). `compose.yaml` la monta dentro de la API como `/secretos/firma.pem`, de solo lectura.

## Qué firma y por qué

Cuando el repartidor confirma una entrega, la API calcula la huella SHA-256 de la foto y la firma con esta llave. La huella y la firma se guardan en la tabla `entrega`. Con `GET /entregas/{id}/verificacion`, el supervisor comprueba dos cosas:

- **foto íntegra:** la foto guardada sigue dando la misma huella (nadie la cambió en el disco);
- **firma válida:** la huella guardada la firmó la llave de Zonalia (nadie cambió la huella en la base para que cuadre con otra foto).

Si se pierde la llave, las entregas ya firmadas se pueden seguir viendo, pero ya no se pueden verificar. Si se filtra, hay que crear otra y anotarlo como incidente.
