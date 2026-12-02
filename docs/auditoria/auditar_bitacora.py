"""Cruza los commits con "IA:" de main contra la bitácora de IA (#53).

Se corre desde la raíz del repo, con main actualizado (git switch main; git pull):

    python docs/auditoria/auditar_bitacora.py --salida docs/auditoria/resultado-2026-12-01.md

Para cada PR integrado (cada merge commit de main) revisa:
- cuántos de sus commits dicen "IA: asistido" o "IA: generado y revisado";
- si alguno de los hashes de ese PR aparece en la columna Commit de docs/bitacora-ia.md.
Escribe una tabla en Markdown. Las filas "FALTA" son las que hay que revisar a mano: falta la
fila en la bitácora o la fila tiene un hash que no es de ese PR. Solo usa la biblioteca estándar.
"""

import argparse
import re
import subprocess
import sys
from pathlib import Path


def git(*args):
    """Corre git y regresa su salida como texto (UTF-8 también en Windows)."""
    return subprocess.run(
        ["git", *args], capture_output=True, text=True, encoding="utf-8", check=True
    ).stdout


def hashes_de_la_bitacora():
    """Hash corto (7) de cada fila de la tabla de "## Registro" -> "fecha integrante"."""
    texto = Path("docs/bitacora-ia.md").read_text(encoding="utf-8")
    registro = texto.split("## Registro", 1)[-1]  # la tabla de arriba es solo el ejemplo
    hashes = {}
    for linea in registro.splitlines():
        if not re.match(r"^\| 20\d\d-\d\d-\d\d", linea):
            continue
        celdas = [c.strip() for c in linea.strip("|").split("|")]
        for h in re.findall(r"\b[0-9a-f]{7,40}\b", celdas[-1]):
            hashes[h[:7]] = celdas[0] + " " + celdas[1]
    return hashes


def auditar():
    """Regresa las líneas del reporte y cuántos PR con IA no tienen fila."""
    hashes_bitacora = hashes_de_la_bitacora()
    merges = git("log", "--first-parent", "--merges", "--format=%H%x09%s", "main").splitlines()
    lineas = [
        "| PR | Título | Commits con IA | Hash en la bitácora | Estado |",
        "| --- | --- | --- | --- | --- |",
    ]
    faltan, usados = 0, set()
    for merge in reversed(merges):
        sha, asunto = merge.split("\t", 1)
        # El asunto del merge es "título del PR (#issue) (#PR)": el último número es el PR.
        numeros = re.findall(r"#(\d+)", asunto)
        numero = "#" + numeros[-1] if numeros else "?"
        titulo = re.sub(r"\s*\(#\d+\)\s*$", "", asunto)
        con_ia, hashes_pr = 0, set()
        for bloque in git("log", "--format=%h%x09%B%x1e", f"{sha}^1..{sha}^2").split("\x1e"):
            bloque = bloque.strip()
            if not bloque:
                continue
            corto, mensaje = bloque.split("\t", 1)
            hashes_pr.add(corto[:7])
            if re.search(r"^IA: ", mensaje, re.MULTILINE):
                con_ia += 1
        encontrados = sorted(hashes_pr & set(hashes_bitacora))
        usados.update(encontrados)
        if con_ia and not encontrados:
            estado = "FALTA"
            faltan += 1
        elif con_ia:
            estado = "OK"
        else:
            estado = "Fila sin commit con IA" if encontrados else "Sin IA"
        lineas.append(
            f"| {numero} | {titulo[:70]} | {con_ia} | {', '.join(encontrados) or '-'} | {estado} |"
        )

    sobrantes = sorted(set(hashes_bitacora) - usados)
    lineas += [
        "",
        f"PR con IA sin fila en la bitácora: {faltan}",
        f"Filas de la bitácora cuyo hash no es de ningún PR integrado: {len(sobrantes)}",
    ]
    lineas += [f"- {h} ({hashes_bitacora[h]})" for h in sobrantes]
    return lineas, faltan


def main():
    parser = argparse.ArgumentParser(description="Cruza commits con IA contra la bitácora")
    parser.add_argument("--salida", help="archivo .md donde se escribe el reporte")
    args = parser.parse_args()
    lineas, faltan = auditar()
    texto = "\n".join(lineas) + "\n"
    if args.salida:
        Path(args.salida).write_text(texto, encoding="utf-8")
        print(f"Listo: {args.salida}. PR con IA sin fila en la bitácora: {faltan}")
    else:
        sys.stdout.buffer.write(texto.encode("utf-8"))


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as error:
        sys.exit("git falló: " + error.stderr)
