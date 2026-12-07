# ITUS · Sistema de gestión académica (base de datos)

Proyecto universitario de bases de datos.

**Equipo:** Ariel Catalán y Miguel Pasten

Gestiona estudiantes, asignaturas, secciones, horarios e inscripciones. **Oracle** lleva el núcleo transaccional y **MongoDB** atiende las lecturas del historial académico, la auditoría y la bitácora.

## Qué incluye

| Carpeta | Contenido |
|---|---|
| [`oracle/`](oracle/) | Modelo relacional, poblado, paquetes PL/SQL, compound trigger y pruebas |
| [`mongo/`](mongo/) | Colecciones con `$jsonSchema`, índices, carga de datos, CRUD y validación |

## Lo más interesante

- **Compound trigger** que valida cupos y choques de horario en cargas masivas y resuelve el error de tabla mutante `ORA-04091`. Ver [análisis y pruebas de Oracle](oracle/ANALISIS_Y_PRUEBAS_ORACLE.md).
- **Modelo documental** con inscripciones embebidas e índices medidos con `explain`. Ver [análisis y pruebas de MongoDB](mongo/ANALISIS_Y_PRUEBAS_MONGO.md).

## Cómo ejecutarlo

Requiere Docker, con Oracle Database 21c XE (contenedor `itus-oracle`) y MongoDB 8 (contenedor `itus-mongo`).

```bash
ORACLE_ADMIN_PWD='tu_clave_de_system' oracle/run_oracle_all.sh
```

```bash
mongo/run_all.sh
```

La clave del usuario de ejemplo está en `01_CREACION_USUARIO.sql`; cámbiala antes de usarla. Los datos de estudiantes son de ejemplo.
