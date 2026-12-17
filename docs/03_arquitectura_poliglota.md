# Arquitectura políglota

Cada motor hace una cosa. **Oracle es la fuente de verdad** y **MongoDB guarda una copia preparada para leer**.

| Necesidad | Motor | Por qué |
|---|---|---|
| Inscribir sin sobrecupo ni choques | Oracle | Transacciones, restricciones y bloqueos |
| Relacionar 13 entidades | Oracle | Claves foráneas y datos sin duplicar |
| Mostrar la cartola completa | MongoDB | Un documento por estudiante, sin unir ocho tablas |

## El documento

```json
{
  "_id": "20007391", "dv": "…", "nombres": "…",
  "carrera": { "idCarrera": 100, "nombre": "…" },
  "inscripciones": [
    { "idSeccion": 1, "siglaAsignatura": "…", "nota": 5.4, "estado": "CONFIRMADA" }
  ]
}
```

- Las inscripciones van **embebidas**: son pocas por estudiante y se leen juntas.
- `auditoria_inscripcion` y `bitacora_errores` van **aparte**: crecen sin límite.
- Los nombres se **duplican** a propósito para no hacer uniones al leer.

## Sincronización

```mermaid
sequenceDiagram
    participant S as oracle_a_mongo.sh
    participant O as Oracle
    participant M as MongoDB
    S->>O: un JSON por estudiante
    O-->>S: 1.000 líneas
    S->>M: replaceOne con upsert
```

Repetirla deja el mismo resultado. Si MongoDB se modifica o se pierde, se reconstruye desde Oracle.

## El costo de tener dos bases

- MongoDB queda atrasado hasta la siguiente sincronización.
- No borra en MongoDB los estudiantes eliminados en Oracle.
- Solo copia `estudiantes`: la auditoría y la bitácora reales viven en Oracle.
- Con 1.000 estudiantes, Oracle solo bastaría. La segunda base se justifica si las lecturas de cartola crecen mucho más que las inscripciones.
