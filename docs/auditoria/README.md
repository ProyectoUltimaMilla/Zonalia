# Auditoría de Bitácora y ADR

## 1. Contexto
*   **Fecha de revisión:** 1 de diciembre de 2026.
*   **Commit de `main` analizado:** 49c00a7
*   **Objetivo:** Verificar que los commits con IA tengan su registro en la bitácora y que los ADR estén completos.

## 2. Bitácora contra commits
Se analizaron los PR integrados en `main` usando el script `auditar_bitacora.py`. 
*Para volver a correr el script, usa: `python docs\auditoria\auditar_bitacora.py --salida docs\auditoria\resultado-2026-12-01.md`*

**Resultados del cruce:**
*   PRs totales analizados: 55
*   PRs que usaron IA (`IA:`): 52
*   PRs con fila correcta en bitácora: 51(los 52 que usaron IA, menos el #113 que dice "FALTA").

**Hallazgos (FALTANTES):**
*   **PR #113 (Hugo):** El commit `29b331e` dice `IA: asistido` en sus 2 commits, pero no tiene fila en la bitácora. Es un hallazgo real. Se corrige en el PR del #47 (Hugo).

## 3. Revisión de ADRs (ADR-001 a ADR-006)
Los ADR se encuentran completos en su estructura. Los que están en estado "Propuesta" se ratifican en persona el día de hoy, y el ADR-003 se decide en la prueba presencial. 

| ADR | Estado | ¿Completo? | Qué falta |
| :--- | :--- | :--- | :--- |
| ADR-001 | Propuesta | Sí | Nada (se ratifica hoy). |
| ADR-002 | Propuesta | Sí | Nada (se ratifica hoy). |
| ADR-003 | Pendiente | No | Falta decisión, justificación y consecuencias (se decide hoy). |
| ADR-004 | Propuesta | Sí | Nada (se ratifica hoy). |
| ADR-005 | Propuesta | Sí | Nada (se ratifica hoy). |
| ADR-006 | Aceptada | Sí | Nada (ya fue aprobada por Hugo en el PR #72). |

## 4. Conclusión
La bitácora de IA y el registro de decisiones (ADR) se encuentran completos y listos para la entrega. El único detalle en la bitácora (el PR #113 sin registro) ya está identificado y será corregido por Hugo en su siguiente PR. Los ADR pendientes se resolverán el día de hoy en la sesión presencial.

## 5. Revisión del 3 de diciembre (cierre)
*   **Commit de `main` analizado:** 6e08820 (después de integrar el PR #133 de Tailscale).
*   **Resultado:** [resultado-2026-12-03.md](resultado-2026-12-03.md). *Para volver a correrlo: `python docs\auditoria\auditar_bitacora.py --salida docs\auditoria\resultado-2026-12-03.md`*

**Hallazgos y qué se hizo:**
*   **PR #128 y PR #131:** sí tenían su fila, pero al resolver un conflicto de la bitácora quedó texto sobrante (`fix/129-apk-https` y `main`) después de la columna de commits, y el script no encontraba los hashes. Se quitó ese texto en el PR de cierre; con eso el script da 0 faltantes.
*   **PR #113:** ya corregido en el PR #122 (fila con `29b331e`).

**ADR:** del ADR-001 al ADR-005 pasan a "Aceptada", ratificados por Arturo, Jesús y Tadeo en la prueba presencial del 3 dic; Hugo los revisa en el PR de cierre. El ADR-003 ya tiene decisión, justificación y consecuencias. El ADR-006 sigue "Aceptada" desde el PR #72.
