# Análisis, Diseño y Pruebas — MongoDB (`itus_nosql`)

Este documento unifica el diseño del modelo documental, las verificaciones contra Oracle y el resumen de todas las ejecuciones reales sobre MongoDB 8.3.13 en Docker (`itus-mongo`, `127.0.0.1:27017`, volumen `mongo_data`).

---

## 1. Arquitectura y reglas de modelado (ITUS)

- **Rol en el proyecto**: descongestionar a Oracle en lecturas masivas (cartola/historial académico) y almacenar auditoría/bitácora, mientras Oracle mantiene el núcleo transaccional ACID (aforo, choque de horarios).
- **Reglas aplicadas**:
  - **Embebido** lo acotado que se lee junto (~4–5 inscripciones por estudiante).
  - **Referencia** lo que crece sin límite (`auditoria_inscripcion` y `bitacora_errores`), verificando integridad manualmente en la aplicación (sin FK automáticas).
  - **Tipos BSON estrictos**: `Date` BSON (UTC 00:00), números sin comillas, `_id` String (RUN sin dígito verificador en `estudiantes`), validación `$jsonSchema` (`strict` / `error`).

### Colecciones (`itus_nosql`)
1. **`estudiantes`**: `_id` (RUN String sin dv), `dv`, `nombres`, `apellidoPaterno`, `apellidoMaterno`, `fechaNacimiento` (`Date`), `carrera` (`{ idCarrera, nombre }`), `inscripciones` (`[{ idInscripcion, periodo, idSeccion, siglaSeccion, siglaAsignatura, asignatura, nota (1.0–7.0 o null), estado, fechaInscripcion }]`).
2. **`auditoria_inscripcion`**: `fechaEvento` (`Date`), `usuarioDb`, `operacionDml`, `tablaAfectada` *(refleja el trigger a nivel de sentencia de Oracle: no guarda `runEstudiante` ni `idSeccion`)*.
3. **`bitacora_errores`**: `runEstudiante` (referencia a `estudiantes._id`), `idSeccion`, `mensajeError`, `fechaError` (`Date`).

---

## 2. Estructura y orden de ejecución (`run_all.sh`)

1. `01_creacion/01_init.js`: crea las 3 colecciones con `$jsonSchema` (`strict`/`error`) y 4 índices (`carrera.idCarrera`, `inscripciones.siglaAsignatura + inscripciones.periodo`, `bitacora_errores { runEstudiante: 1, fechaError: -1 }`, `auditoria_inscripcion { fechaEvento: -1 }`).
2. `02_datos/02_seed_generar.py`: lee el poblado determinista de Oracle (`02_CREACION_POBLADO_TABLAS.sql`), calcula el `dv` por módulo 11 y genera `02_datos/data/estudiantes.json`.
3. `02_datos/02_seed_cargar.js`: carga los 1000 documentos y 4500 inscripciones embebidas con `insertMany`.
4. `03_operaciones/03_crud.js` y `04_validacion.js`: batería CRUD completa, medición con `explain("executionStats")` y pruebas de rechazo/aceptación de `$jsonSchema`.
5. `04_pruebas/resultados_mongo/`: salidas crudas sin editar (`00_t0_ping.txt` a `04_validacion.txt`).

---

## 3. Resumen de ejecuciones reales (`04_pruebas/resultados_mongo/`)

| Paso | Script / Acción | Salida | Resultado observado |
|---|---|---|---|
| **T0** | `docker run ... mongo:8` + ping | `00_t0_ping.txt` | `{ ok: 1 }`; `ss -ltn` muestra solo `127.0.0.1:27017`. |
| **T1** | `01_creacion/01_init.js` | `01_init.txt` | 3 colecciones con `$jsonSchema` (strict/error) + 4 índices creados. |
| **T2 (gen)** | `02_datos/02_seed_generar.py` | `02_seed_generar.txt` | **26 verificaciones OK**: 1000 estudiantes, 4500 inscripciones (450 con `nota: null`), 15 carreras, 120 asignaturas, 150 secciones. |
| **T2 (carga)** | `02_datos/02_seed_cargar.js` | `02_seed_cargar.txt` | `insertMany` 1000 docs; 4500 inscripciones embebidas. |
| **T3** | `03_operaciones/03_crud.js` | `03_crud.txt` | CRUD completo + `explain("executionStats")` + cierre semestral. |
| **T4** | `03_operaciones/04_validacion.js` | `04_validacion.txt` | 6 pruebas negativas rechazadas (código 121), 1 positiva insertada, +2 negativas en auditoría/bitácora. |
| **Repetibilidad** | `run_all.sh` | todos | Corrido 2 veces seguidas; `03_crud.txt` idéntico salvo `ObjectId`/fechas. |

### Métricas y operaciones clave (`03_crud.txt`)
- **Cartola por `_id`**: plan `EXPRESS_IXSCAN`, `docsExamined: 1`, `executionTimeMillis: 0`.
- **Búsqueda por `siglaAsignatura + periodo`**: `FETCH > IXSCAN`, 60 docs / 60 claves, `0 ms`.
- **Cierre semestral (`updateMany` + `arrayFilters`)**: 450 notas `null` antes → `matchedCount: 450`, `modifiedCount: 450` → 0 `null` después. Al repetirlo da `matchedCount: 0` (no es error).
- **Borrado lógico y limpieza**: anulación de inscripción vía `inscripciones.$.estado = "ANULADA"` (equivalente a Oracle); limpieza exclusiva de documentos de prueba (`_id` `99999999`/`99999998`, `usuarioDb = TEST_ITUS`, `mensajeError` con prefijo `[TEST ITUS]`).

---

## 4. Incidencias resueltas y decisiones de diseño

- **`mongoimport` no disponible**: se resolvió cargando con `insertMany` desde `mongosh`.
- **Correcciones previas a la corrida final**: en `01_init.js` se reemplazó `const db = db.getSiblingDB(...)` por `db = ...` (evita error TDZ en `mongosh`); en `02_seed_cargar.js` se corrigió el bucle de inserción; en `04_validacion.txt` `codeName` aparece como `undefined` aunque el código `121` sí se reporta (cosmético).
- **Verificación contra los `.sql`**: `02_seed_generar.py` parseó y verificó conteos, unicidades, rangos y módulo 11 contra el texto de los `.sql` de Oracle.
- **Decisiones de diseño respecto a Oracle**:
  - `auditoria_inscripcion` y `bitacora_errores` inician vacías en la semilla (en Oracle el trigger se crea después del poblado y ningún objeto puebla `bitacora_errores`) y usan `ObjectId` en `_id`.
  - Campos desnormalizados en `estudiantes`: `carrera.nombre`, `periodo`, `siglaSeccion`, `siglaAsignatura`, `asignatura`, `estado = "CONFIRMADA"`.
  - Integridad referencial manual: al borrar un estudiante de prueba con `deleteOne`, su registro en `bitacora_errores` quedó huérfano y se limpió explícitamente en `03_crud.js`.
