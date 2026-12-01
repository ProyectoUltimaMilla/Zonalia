"""Exporta la documentación OpenAPI de la API a un archivo JSON (#45).

    python -m zonalia.api.exportar_openapi ../docs/api/openapi.json

No necesita la base: FastAPI arma el documento solo con el código. Se vuelve a correr
cada vez que cambia una ruta, para que docs/api/openapi.json no se quede atrás.
"""

import json
import sys
from pathlib import Path

from zonalia.api.main import app


def exportar(destino: Path) -> int:
    """Escribe el documento y regresa cuántas operaciones (ruta + método) trae."""
    documento = app.openapi()
    destino.parent.mkdir(parents=True, exist_ok=True)
    destino.write_text(json.dumps(documento, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return sum(len(metodos) for metodos in documento["paths"].values())


if __name__ == "__main__":
    ruta = Path(sys.argv[1] if len(sys.argv) > 1 else "../docs/api/openapi.json")
    print(f"{exportar(ruta)} operaciones exportadas a {ruta}")
