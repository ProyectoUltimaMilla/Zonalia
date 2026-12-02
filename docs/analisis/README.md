# Análisis de entregas y fallas (#36)

## De dónde salen los datos

| Indicador | Fuente | Cómo se calcula (`servicios/src/zonalia/analisis/indicadores.py`) |
| --- | --- | --- |
| Paquetes por día y zona | PostgreSQL, `paquete.recibido_en` | Paquetes recibidos cada día en cada zona, en hora de Aguascalientes; los últimos 14 días completos. Un último día con menos de la mitad de un día normal se quita porque está incompleto |
| Entregas al primer intento por zona | MongoDB, `eventos` de tipo `entrega` (#29) | Por cada paquete se toma solo su primer intento; el porcentaje es cuántos de esos primeros intentos fueron `entregado` |
| Tiempo promedio por entrega por repartidor | MongoDB, `eventos` de tipo `entrega` | Minutos entre una entrega y la siguiente del mismo repartidor el mismo día; los huecos de más de 2 horas (comida, regreso al centro) no cuentan |
| Colonias con más entregas fallidas | MongoDB `incidencias` y PostgreSQL `colonia` | Fallas por colonia, las 15 con más, con su zona y el motivo más común |

Todo se lee con la cuenta de análisis (#33), que no puede escribir ni ver los datos personales del destinatario. Los cálculos tienen pruebas en `servicios/tests/test_analisis.py`.

## Cómo se generan

Desde `servicios`, con la base y MongoDB arriba y el ETL del #29 ya corrido:

```powershell
python -m zonalia.analisis.reportes ../docs/analisis
```

Guarda las 4 gráficas en esta carpeta y `resumen.md` con los números de cada una. La API da las mismas gráficas en `GET /reportes/{indicador}` (admin y supervisor), con `indicador` igual a `paquetes-por-dia`, `primer-intento`, `minutos-por-entrega` o `fallas-por-colonia`.

## Las gráficas

![Paquetes recibidos por día y zona](1_paquetes_por_dia_y_zona.png)

![Entregas al primer intento por zona](2_primer_intento_por_zona.png)

![Tiempo promedio por entrega por repartidor](3_minutos_por_entrega.png)

![Las 15 colonias con más entregas fallidas](4_fallas_por_colonia.png)

Los números exactos de cada gráfica están en [resumen.md](resumen.md).

## Lo que hay que saber de los datos

- Son los 100 000 paquetes sintéticos de la semilla 2026 (#15), del 1 de junio al 22 de octubre de 2026. Ningún dato es real.
- En los datos generados cada paquete tiene un solo intento de entrega, así que "primer intento" coincide con el porcentaje de entregas logradas. Con datos reales, donde un paquete fallido se vuelve a asignar, el cálculo ya toma solo el primer intento.
- El generador reparte las fallas y los tiempos de forma pareja entre zonas y repartidores, así que las diferencias entre ellos son pequeñas.

## Conclusiones

**Volumen:** La zona que recibe más paquetes segun los datos recolectados durante 14 dias es la Zona oriente con 2553 paquetes, mientras que la que recibe menos es el centro con 916. Al comparar con el balance del issue #9, considero que el reparto sí se sostiene porque se asignaron más recursos a las zonas con mayor demanda.

**Primer intento:** La zona con el porcentaje más bajo de entregas al primer intento son Poniente y Sur, ambas con un 87.8%, lo cual está por debajo de la zona más eficiente , Centro, con 88.3%, por una diferencia de 0.5 puntos porcentuales lo cual es muy poco como para decir que una zona es mas eficiente que otra.

**Tiempo por entrega:** El repartidor más rápido es rep14, con un promedio de 14.2 minutos por entrega, mientras que el más lento es rep02, con 16.8 minutos. Esta diferencia de 2.6 minutos podría deberse a la cantidad de paquetes asignados, las distancias entre domicilios o las condiciones de las zonas donde realizan sus entregas.
**Fallas:** Las colonias con más entregas fallidas son Agricultura, con 36 fallas; Pirules INFONAVIT, con 35; y Cerrada de la Mezquitera, también con 35. Los motivos principales incluyen el rechazo del paquete por parte del destinatario, las zonas de difícil acceso y las direcciones incompletas. Para reducir estas fallas, propondría avisar al cliente antes de realizar la entrega, verificar las direcciones y organizar mejor las rutas de los repartidores.

**Límite:** Dado que estos datos son sintéticos (generados con semilla fija), los resultados son ideales y no representan completamente las condiciones reales. Con datos reales, cambiarían los resultados debido al tráfico, la lluvia, los retrasos, las direcciones confusas, la ausencia de los destinatarios y otros problemas que pueden afectar los tiempos y el éxito de las entregas.