"""Textos de la documentación OpenAPI (#45): descripción general, grupos y errores.

FastAPI arma /docs y /openapi.json solo con el código: el docstring de cada función es su
descripción, los modelos de pydantic son los cuerpos y aquí se declaran los errores que
cada ruta puede responder, con un ejemplo de lo que regresa.
"""

from typing import Any

DESCRIPCION = """
API de **Zonalia**: asignación y seguimiento de paquetes de última milla en
Aguascalientes, fragmentada por zona (Centro, Norte, Oriente, Sur y Poniente).

**Cómo autenticarse**

1. `POST /auth/login` con usuario y contraseña regresa un `access_token` (JWT, 8 horas).
2. En **Authorize** (arriba a la derecha) pega el token. Cada petición lo manda como
   `Authorization: Bearer TOKEN`.

**Roles:** `admin` (todo), `supervisor` (paquetes, asignaciones, manifiestos y reportes) y
`repartidor` (su ruta y sus entregas). Si el rol no alcanza, la API responde `403`.

**Errores:** todos regresan JSON con un campo `detail` que explica qué pasó.
"""

GRUPOS = [
    {"name": "autenticación", "description": "Inicio de sesión con JWT (#13)."},
    {"name": "paquetes", "description": "Zonas, paquetes y asignación a repartidores (#21)."},
    {"name": "usuarios", "description": "Alta, cambios y baja de usuarios (#28)."},
    {
        "name": "entregas",
        "description": "Ruta del repartidor y confirmación con foto, ubicación y firma (#27).",
    },
    {"name": "manifiestos", "description": "Importación de manifiestos CSV y JSON (#30)."},
    {"name": "reportes", "description": "Gráficas del análisis de entregas (#36)."},
    {"name": "mapa", "description": "Dónde se entregó cada paquete, sin rutas (#54)."},
    {"name": "monitoreo", "description": "Estado de los 4 nodos (#32)."},
    {
        "name": "demostración",
        "description": "Botones para simular caídas de nodos en la presentación; "
        "apagado por omisión (#140).",
    },
    {"name": "salud", "description": "Prueba de vida para Docker y el monitoreo."},
]

_ERRORES: dict[int, tuple[str, str]] = {
    401: (
        "Falta el token, es inválido, expiró o la cuenta está desactivada",
        "El token expiró",
    ),
    403: ("Tu rol no tiene permiso para esta acción", "Tu rol no tiene permiso para esta acción"),
    404: ("No existe lo que se busca", "La zona 9 no existe"),
    409: (
        "Choca con el estado actual de los datos",
        "El repartidor 7 ya tiene 60 paquetes, su capacidad del día",
    ),
    413: ("El archivo pesa más de lo permitido", "La foto pesa más de 5 MB"),
    415: ("Tipo de archivo no aceptado", "Sube un archivo .csv o .json"),
    422: (
        "Los datos no tienen el formato esperado",
        "Los datos no tienen el formato esperado",
    ),
    429: (
        "Demasiados intentos; espera antes de volver a intentar",
        "Demasiados intentos fallidos. Intenta de nuevo en 15 minutos",
    ),
    502: (
        "Otro servicio respondió con error",
        "El agente de N3 no respondió",
    ),
    503: ("Un servicio del que depende no responde", "MongoDB (N4) no responde"),
}


def errores(*codigos: int) -> dict[int | str, dict[str, Any]]:
    """Errores que responde una ruta, para el parámetro responses= de FastAPI."""
    return {
        codigo: {
            "description": _ERRORES[codigo][0],
            "content": {
                "application/json": {"example": {"detail": _ERRORES[codigo][1]}},
            },
        }
        for codigo in codigos
    }
