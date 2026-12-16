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

## Cómo levantarlo con Docker

Requiere Docker con Compose. No hace falta instalar Oracle ni MongoDB: se usan las imágenes `gvenzl/oracle-xe:21-slim-faststart` (Oracle Database 21c XE) y `mongo:8`.

```bash
cp .env.example .env      # cambia la clave de SYSTEM si quieres
./levantar.sh
```

`levantar.sh` hace todo en orden:

1. Levanta los contenedores `itus-oracle` y `itus-mongo` con `docker compose up -d`.
2. Espera a que ambos estén listos.
3. Ejecuta `oracle/run_oracle_all.sh`, que crea el usuario `USER_UNIVERSIDAD`, las tablas, el poblado (1000 estudiantes y 4500 inscripciones), la ampliación y los paquetes PL/SQL.
4. Ejecuta `mongo/run_all.sh`, que crea las colecciones con su validación e índices, carga los 1000 estudiantes y corre las pruebas CRUD y de validación.

Se puede repetir las veces que quieras, porque recrea todo desde cero. La primera vez, Oracle avisa `ORA-01918` porque intenta borrar un usuario que todavía no existe. Es esperado.

Para conectarte a la base después:

| Base | Conexión |
|---|---|
| Oracle | `localhost:1521/XEPDB1`, usuario `USER_UNIVERSIDAD`, clave en `oracle/02_creacion_y_poblado/01_CREACION_USUARIO.sql` |
| MongoDB | `mongodb://127.0.0.1:27017`, base `itus_nosql` |

Sirve cualquier cliente, como SQL Developer, DBeaver o MongoDB Compass. Para apagar todo, usa `docker compose down`, o `docker compose down -v` si también quieres borrar los datos de MongoDB.

Las claves de este repositorio son de ejemplo. Cámbialas si vas a usarlo fuera de tu equipo. Los datos de estudiantes son de prueba.

## Sobre el proyecto

Este es un proyecto universitario desarrollado por Ariel Catalán y Miguel Pasten en 2026. Después de la entrega se le incorporaron mejoras.

## Licencia

[MIT](LICENSE)
