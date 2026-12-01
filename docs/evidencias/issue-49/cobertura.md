# Cobertura de pruebas (#49)

La rúbrica pide 60 % o más de cobertura en `servicios/`. El CI lo exige en cada PR: el paso *Pruebas y cobertura* del job `servicios` corre `pytest --cov=zonalia --cov-fail-under=60` y falla si baja de 60 %.

## Resultado

| Momento | Pruebas | Cobertura total |
| --- | --- | --- |
| Antes de #49 (con los PR de hoy ya integrados) | 186 pasan, 3 se saltan | 87 % |
| Después de #49 | 199 pasan, 3 se saltan | 91 % |

Las 3 que se saltan usan la base real y solo corren con `ZONALIA_PRUEBA_BD=1` (`docs/seguridad/inyeccion.md`).

## Por parte (lo que pide el issue: datos, análisis y generador)

| Parte | Antes | Después | Qué faltaba y qué se agregó |
| --- | --- | --- | --- |
| `analisis/datos_analisis.py` | 41 % | 100 % | Leer entregas de MongoDB y unirlas con zonas y repartidores, incluso sin entregas. Pruebas con bases falsas en `tests/test_datos_analisis.py` |
| `analisis/reportes.py` | 51 % | 98 % | Generar cada una de las 4 gráficas y `main()`, que guarda los PNG y `resumen.md` |
| `datos/eventos.py` | 50 % | 100 % | La URI de MongoDB con contraseñas con símbolos y que una falla de MongoDB no tumbe la entrega |
| `analisis/` (todo) | 79 % | 95 % | |
| `datos/` (todo) | 90 % | 92 % | |
| `generador/generar.py` | 95 % | 95 % | Ya estaba cubierto (`tests/test_generador.py`); solo falta el `__main__.py` de 2 líneas que llama a `main()` |

Sin probar a propósito: los `__main__.py` del monitoreo, el vigilante y la limpieza son ciclos infinitos que solo llaman funciones que sí tienen pruebas (`medicion.py`, `decision.py`, `tareas.py`).

## Cómo repetirlo

```bash
cd servicios
pytest --cov=zonalia --cov-report=term-missing
```

La columna `Missing` dice qué líneas de cada archivo no pasan por ninguna prueba.

## App (Flutter)

`flutter test` en el job `app` del CI: 66 pruebas de widget y de lógica pasan (login, navegación, panel, asignación, usuarios, repartidor, persistencia sin señal, manifiesto y reportes). La rúbrica pide el 60 % solo en servicios; la app no mide cobertura.

## Captura

`2026-11-30_issue-49_general_ci-cobertura.png`: el paso *Pruebas y cobertura* del CI de este PR con el TOTAL.
