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

## Tecnologías

| Tecnología | Uso en el proyecto |
|---|---|
| Oracle XE 21c y PL/SQL | Fuente de verdad, reglas de negocio, reportes y auditoría |
| MongoDB 8 | Copia de lectura con un documento por estudiante |
| Docker Compose | Levanta las dos bases en local |
| Bash | Automatiza la carga, la sincronización y las pruebas |

## Cómo ejecutarlo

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

## Documentación

Requerimientos, modelo de datos, arquitectura y límites: [documentación del proyecto](docs/documentacion.md).

## Equipo

Proyecto académico, Ingeniería en Informática, Duoc UC.

Hecho en equipo por **Ariel Catalán y Miguel Pasten** (2026). Esta versión se revisó después de la entrega: se corrigieron errores y se añadieron la sincronización y las pruebas de reglas.

## Versiones

| Versión | Qué es |
|---|---|
| [v1.0.0](https://github.com/miguelpastenm-web/acad-itus-arquitectura-poliglota/releases/tag/v1.0.0) | Proyecto académico en equipo |
| [v1.1.0](https://github.com/miguelpastenm-web/acad-itus-arquitectura-poliglota/releases/tag/v1.1.0) | Se levanta completo con Docker |
| [v2.0.0](https://github.com/miguelpastenm-web/acad-itus-arquitectura-poliglota/releases/tag/v2.0.0) | Errores corregidos, reglas resistentes a concurrencia y sincronización de Oracle a MongoDB |
| [v2.0.1](https://github.com/miguelpastenm-web/acad-itus-arquitectura-poliglota/releases/tag/v2.0.1) | Documentación en un solo archivo |
| [v2.0.2](https://github.com/miguelpastenm-web/acad-itus-arquitectura-poliglota/releases/tag/v2.0.2) | README con equipo, tecnologías y versiones |

## Próximo paso

Sincronización por eventos: que MongoDB se actualice poco después de cada cambio en Oracle. Está planificada, todavía no implementada.

## Licencia

[MIT](LICENSE)
