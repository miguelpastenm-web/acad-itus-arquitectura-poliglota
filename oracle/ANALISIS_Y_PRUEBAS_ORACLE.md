# Análisis, Evolución (v1 → v2) y Pruebas — Oracle (`USER_UNIVERSIDAD`)

Este documento unifica el análisis técnico, la comparación entre los scripts antiguos (v1) y los vigentes (v2), y el resumen de todas las pruebas reales ejecutadas sobre Oracle Database 21c XE (`itus-oracle`, PDB `XEPDB1`).

---

## 1. Estructura y orden de ejecución vigente (`v2`)

1. `01_modelo/`: Modelo relacional (`00_MODELO_RELACIONAL.pdf`).
2. `02_creacion_y_poblado/`:
   - `01_CREACION_USUARIO.sql` (ejecutar como `SYSTEM` en `XEPDB1`)
   - `02_CREACION_POBLADO_TABLAS.sql` (1000 estudiantes, 15 carreras, 120 asignaturas, 150 secciones, 4500 inscripciones — 450 con `nota_final` en `NULL`)
   - `05_AMPLIACION_DE_TABLAS.sql` (agrega `prerrequisito`, `bitacora_errores` y columna `estado_inscripcion` en `inscripcion`)
3. `03_programas/` (versión vigente `v2`):
   - `pkg_gestion_inscripciones_v2.sql`
   - `pkg_reportes_academicos_informe2.sql`
   - *(En `03_programas/referencia_v1/` se conservan los scripts originales `pkg_gestion_inscripciones.sql` y `pkg_reportes_academicos.sql` solo como respaldo histórico de la comparación v1 vs v2).*
4. `04_operaciones/`:
   - `03_EMISION_COMPROBANTE_HORARIO.sql`
   - `04_RANKING_RENDIMIENTO_ACADEMICO.sql`
   - *(Nota: en SQL*Plus requieren `/` al final por stdin para ejecutar el bloque anónimo; en SQL Developer corren directo con F5).*
5. `run_oracle_all.sh`: reconstruye el esquema completo desde cero usando la versión `v2` y guarda las salidas crudas en `05_pruebas/resultados_oracle/v2/`.

---

## 2. Evolución del script antiguo (v1) al nuevo vigente (v2)

| Aspecto | Versión antigua (`v1` — en `referencia_v1/` y `base_v1/`) | Versión vigente (`v2` — en `03_programas/` y `v2/`) |
|---|---|---|
| **Trigger de validación (`TRG_VALIDAR_INSCRIPCION`)** | Trigger `BEFORE EACH ROW`. Llamaba a `fn_verificar_cupos`, la cual consultaba la propia tabla `inscripcion`. | **Compound Trigger (`COMPOUND`)**. Acumula las filas en memoria y valida aforo y choque de horario en `AFTER STATEMENT`. |
| **Comportamiento en `INSERT ... SELECT` multifila** | Fallaba por **tabla mutante (`ORA-04091`)**. El `WHEN OTHERS THEN RETURN 0` de `fn_verificar_cupos` ocultaba el error real y devolvía un falso `ORA-20001` ("Aforo superado") incluso en secciones con vacantes (ej. sección 10). | **Sin `ORA-04091`**. Inserciones válidas de 3 filas pasan (`3 rows created`); lotes que exceden cupo o chocan horario se rechazan completos sin dejar inserciones parciales. |
| **Reportes (`PKG_REPORTES_ACADEMICOS`)** | `CASE` del día de la semana escrito inline dentro del procedimiento. | Extraído a función privada `fn_formatear_dia`; salida funcional idéntica para carrera 100 (67 estudiantes). |
| **Restauración limpia** | Re-ejecutar `02` sobre una base existente borraba triggers y FKs de `05` (`DROP TABLE ... CASCADE CONSTRAINTS`), y re-ejecutar `05` fallaba con `ORA-00955`/`ORA-00001`. | `run_oracle_all.sh` reconstruye en orden limpio (`01 → 02 → 05 → v2 → informe2`) con 0 errores inesperados y todas las FKs activas. |

### Diagnóstico confirmado del `ORA-04091` (`base_v1/15_diagnostico_ora04091.txt`)
Se replicó en entorno aislado (`inscripcion_test`, `fn_cupos_debug` sin bloque `EXCEPTION`, `trg_debug_test` de fila):
- Con 1 fila (`INSERT ... VALUES`): `1 row created.`
- Con 3 filas (`INSERT ... SELECT`): `ORA-04091: table USER_UNIVERSIDAD.INSCRIPCION_TEST is mutating, trigger/function may not see it`.
Esto confirmó por qué la `v1` enmascaraba el error de tabla mutante como `ORA-20001` y validó la necesidad del **Compound Trigger** en `v2`.

---

## 3. Resumen de pruebas reales ejecutadas (`05_pruebas/resultados_oracle/`)

### Estado de esquema limpio (`v2/00_verificacion.txt` y `v2/26_prueba_p_conteo_objetos.txt`)
- **Objetos válidos**: 13 `TABLE`, 20 `INDEX`, 9 `SEQUENCE`, 2 `PACKAGE`, 2 `PACKAGE BODY` (`VALID`), 2 `TRIGGER` (`ENABLED` y `VALID`), 0 errores en `user_errors`.
- **Constraints**: `estado_inscripcion` (`NOT NULL`, default `'CONFIRMADA'`), `CK_INS_ESTADO`, `CK_INS_NOTA`, y las 4 FKs (`FK_BITACORA_EST`, `FK_BITACORA_SEC`, `FK_PRERREQ_ASIG`, `FK_PRERREQ_REQ`) `ENABLED`.
- **Conteos iniciales**: 1000 estudiantes, 15 carreras, 120 asignaturas, 150 secciones, 600 malla, 400 horarios, 4500 inscripciones (450 con `nota_final` `NULL`), 14 prerrequisitos, `bitacora_errores` 0, `auditoria_inscripcion` 0.

### Resultados de pruebas funcionales (`v2/10_` a `v2/27_`)
Todas las pruebas de validación se ejecutaron con `ROLLBACK` al final (salvo el cierre semestral `25_`, que hace `COMMIT`, seguido de un reset limpio verificado en `v2_reset/`):

| Prueba | Archivo | Resultado observado |
|---|---|---|
| **a) Insert 1 fila con cupo** (RUN 20014782, secc. 10) | `10_prueba_a_insert_con_cupo.txt` | `1 row created.` (secc. 10: 29 → 30 → 29 tras rollback). |
| **b) Sección llena** (secc. 42, cupo 25, 31 inscritos) | `11_prueba_b_aforo_ORA20001.txt` | `ORA-20001: Aforo superado: la seccion 42 no cuenta con vacantes disponibles.` |
| **c) Choque de horario** (RUN 20007391, secc. 10) | `12_prueba_c_horario_ORA20002.txt` | `ORA-20002: Conflicto de horario: el estudiante RUN 20007391 ya tiene clases en ese bloque.` |
| **d) Multifila 3 filas válidas** (secc. 118, 105, 135) | `13_prueba_d_insert_select_3_validas.txt` | `3 rows created.` Sin `ORA-04091` (4500 → 4503 → 4500). |
| **e) Multifila excede aforo** (3 filas en secc. 5, 1 vacante) | `14_prueba_e_insert_select_excede_aforo.txt` | `ORA-20001`. Rechazo atómico: total 4500/4500, secc. 5 queda en 29/29. |
| **f) Multifila con choque** (secc. 2 y 82) | `15_prueba_f_insert_select_choque.txt` | `ORA-20002`. Total queda en 4500/4500. |
| **g) Funciones públicas y privada** | `16_prueba_g_funciones_y_privada.txt` | `fn_cupo_maximo`/`fn_verificar_cupos` OK; `fn_contar_inscritos` privada da `PLS-00302` (PL/SQL) / `ORA-00904` (SQL). |
| **h) Auditoría DML** | `17_prueba_h_auditoria.txt` | `auditoria_inscripcion` pasa 0 → 1 fila (`INSERT`, `INSCRIPCION`, `USER_UNIVERSIDAD`). |
| **i) Bloque 03 y 04 (con `/`)** | `18_prueba_i_03_comprobante.txt`, `19_prueba_i_04_ranking.txt` | `03`: comprobante de 5 ramos / 15 módulos; `04`: Top 5 `ELE2101-01` + VARRAY de 5 RUN. |
| **j) Reporte horarios carrera 100** | `20_prueba_j_reporte_carrera100.txt` | 67 estudiantes listados sin errores; salida idéntica a la v1. |
| **k) Total matrículas activas** | `21_prueba_k_total_matriculas_activas.txt` | `4500`. |
| **l–n) Manejo de excepciones (03, 04 y reportes)** | `22_a_`, `22_b_`, `23_a_`, `23_b_`, `24_`, `27_` | Captura correcta de RUN inexistente, sin ramos, sección inexistente, sección sin notas, menos de 5 notas y carrera inexistente. |
| **o) Cierre semestral (`COMMIT`)** | `25_prueba_o_cierre_semestral.txt` | 450 notas `NULL` → `1.0` (`Notas regularizadas a 1.0: 450`); `auditoria_inscripcion` 0 → 1 fila (`UPDATE`). |

### Carpetas de resultados incluidas
- `05_pruebas/resultados_oracle/v2/`: reconstrucción limpia + batería completa de pruebas (`00_` a `27_`).
- `05_pruebas/resultados_oracle/v2_reset/`: reset final dejando la base limpia con las 450 notas `NULL` originales y auditoría en 0.
- `05_pruebas/resultados_oracle/v2_recreacion/`: prueba de recreación tras mover carpetas.
- `05_pruebas/resultados_oracle/base_v1/`: salidas originales de la versión `v1` y diagnóstico `ORA-04091`.
