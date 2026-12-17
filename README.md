# ITUS · Persistencia políglota con Oracle y MongoDB

Sistema de gestión académica de una institución ficticia (ITUS): estudiantes, asignaturas, secciones, horarios e inscripciones. Va desde las necesidades del negocio hasta dos bases de datos conectadas, cada una con su función.

```mermaid
flowchart LR
    A[Toma de ramos] -->|transacciones| O[(Oracle<br/>fuente de verdad)]
    O -->|sincronización| M[(MongoDB<br/>copia de lectura)]
    M -->|un documento| C[Cartola del estudiante]
    O -->|PL/SQL| R[Reportes, auditoría<br/>y bitácora]
```

## Qué demuestra

- **Modelado:** 13 tablas en tercera forma normal y un modelo documental derivado de ellas.
- **Reglas en la base de datos:** aforo y choques de horario con un *compound trigger*, resistente a dos sesiones que pelean el último cupo.
- **PL/SQL:** packages, cursores, `RECORD`, `VARRAY`, excepciones y transacción autónoma.
- **MongoDB:** `$jsonSchema`, índices medidos con `explain` y CRUD.
- **Arquitectura:** sincronización de Oracle a MongoDB, repetible.

## Documentación

1. [Requerimientos](docs/01_requerimientos.md)
2. [Modelo de datos y normalización](docs/02_modelo_de_datos.md)
3. [Arquitectura políglota](docs/03_arquitectura_poliglota.md)
4. [Errores corregidos, límites y próximos pasos](docs/04_evolucion.md)

## Cómo levantarlo

Requiere Docker con Compose.

```bash
cp .env.example .env
./levantar.sh
```

`levantar.sh` inicia Oracle XE 21c y MongoDB 8, construye el esquema, carga los datos, sincroniza y ejecuta las pruebas de MongoDB.

Para comprobar las reglas de Oracle:

```bash
printf '@/scripts/pruebas/reglas.sql\nEXIT\n' | docker exec -i itus-oracle sqlplus -S -L 'USER_UNIVERSIDAD/CambiaEstaClave1*@//localhost:1521/XEPDB1'
oracle/pruebas/concurrencia.sh
```

Las claves son de ejemplo y las bases solo escuchan en tu propio equipo. Todos los datos de personas son inventados.

## Sobre el proyecto

Basado en un proyecto universitario en equipo de **Ariel Catalán y Miguel Pasten** (2026). Esta versión se revisó después de la entrega: se corrigieron errores y se añadieron la sincronización y las pruebas de reglas.

## Licencia

[MIT](LICENSE)
