# Documentación de ITUS

1. [Requerimientos](#requerimientos)
2. [Modelo de datos](#modelo-de-datos)
3. [Arquitectura políglota](#arquitectura-políglota)
4. [Errores corregidos, límites y próximos pasos](#errores-corregidos-límites-y-próximos-pasos)
5. [Versiones](#versiones)

## Requerimientos

### El problema

ITUS administra 15 carreras, 1.000 estudiantes, 60 profesores y 150 secciones por periodo. En pocos días de toma de ramos se concentran unas 4.500 inscripciones. Las validaciones dependían de la aplicación cliente y de planillas: el comprobante de horario podía tardar hasta 48 horas, y cada aplicación debía repetir las mismas reglas.

### Necesidades y cómo se resuelven

| Necesidad | Resuelta con |
|---|---|
| Impedir sobrecupo y choques de horario | Trigger `trg_validar_inscripcion` |
| Conocer las vacantes de una sección | `pkg_gestion_inscripciones` |
| Emitir el comprobante de horario | Bloque PL/SQL con cursores anidados |
| Ver los cinco mejores de una sección | Bloque PL/SQL con `VARRAY` |
| Cerrar el semestre | `prc_cierre_semestral` |
| Reportar horarios por carrera y matrículas | `pkg_reportes_academicos` |
| Saber quién modificó inscripciones | `trg_auditoria_inscripcion` |
| Saber qué inscripciones se rechazaron | `bitacora_errores` |
| Entregar la cartola completa en una lectura | Colección `estudiantes` en MongoDB |

### Reglas de negocio

- El aforo real de una sección es el menor entre sus cupos y la capacidad de la sala.
- Un estudiante no puede tener dos clases el mismo día y bloque.
- Una inscripción no se borra: pasa a `ANULADA`, y entonces no ocupa cupo ni recibe nota.
- Las notas van de 1,0 a 7,0.
- Un estudiante inscribe ramos de la malla de su carrera (se cumple en los datos; ver [límites](#límites-que-siguen)).

## Modelo de datos

### Modelo entidad-relación

```mermaid
erDiagram
    CARRERA ||--o{ ESTUDIANTE : matricula
    CARRERA ||--o{ MALLA_CURRICULAR : define
    ASIGNATURA ||--o{ MALLA_CURRICULAR : integra
    ASIGNATURA ||--o{ PRERREQUISITO : exige
    ASIGNATURA ||--o{ SECCION : dicta
    PROFESOR ||--o{ SECCION : imparte
    SALA ||--o{ SECCION : aloja
    SECCION ||--|{ HORARIO : ocurre
    BLOQUE_HORARIO ||--o{ HORARIO : ubica
    ESTUDIANTE ||--o{ INSCRIPCION : toma
    SECCION ||--o{ INSCRIPCION : recibe
    ESTUDIANTE |o--o{ BITACORA_ERRORES : origina
    SECCION |o--o{ BITACORA_ERRORES : afecta
    AUDITORIA_INSCRIPCION {
        number id_auditoria PK
        date fecha_evento
        string usuario_db
        string operacion_dml
    }
```

El [modelo inicial en PDF](../oracle/01_modelo/00_MODELO_RELACIONAL.pdf) tiene las diez tablas base. Después se agregaron `prerrequisito`, `bitacora_errores` y `auditoria_inscripcion`.

### Normalización

Recorrido explicativo: parte de la planilla de la que saldrían estos datos y muestra por qué el modelo cumple cada forma normal.

**Sin normalizar.** Una fila por estudiante, con listas dentro:

```
(run, nombre, carrera, { sigla, asignatura, seccion, profesor, sala, capacidad,
                         { dia, bloque, hora_inicio, hora_termino }, nota })
```

**1FN: un valor por celda.** Se eliminan las listas: una fila por estudiante, sección, día y bloque. La clave pasa a ser `(run, seccion, dia, bloque)` y los datos se repiten mucho.

**2FN: nada depende de solo una parte de la clave.**

| Depende de | Datos | Tabla |
|---|---|---|
| `run` | nombre, carrera | `estudiante` |
| `seccion` | asignatura, profesor, sala, cupos | `seccion` |
| `(seccion, dia, bloque)` | horas del módulo | `horario` |
| `(run, seccion)` | nota, fecha, estado | `inscripcion` |

**3FN: nada depende de otro atributo que no sea la clave.**

| Dependencia transitiva | Se separa en |
|---|---|
| carrera → nombre de la carrera | `carrera` |
| asignatura → sigla, nombre | `asignatura` |
| profesor → nombres | `profesor` |
| sala → sigla, capacidad | `sala` |
| bloque → hora de inicio y término | `bloque_horario` |

Las relaciones de muchos a muchos tienen su propia tabla: `malla_curricular` (carrera y asignatura, con el nivel) y `prerrequisito` (asignatura y asignatura).

### Decisiones discutibles

- El dígito verificador se puede calcular desde el RUN; se guarda por comodidad.
- `sigla_seccion` repite la sigla de la asignatura dentro de un texto.
- El periodo es un texto en `seccion`; con varios periodos convendría una tabla propia.

## Arquitectura políglota

Cada motor hace una cosa. **Oracle es la fuente de verdad** y **MongoDB guarda una copia preparada para leer**.

| Necesidad | Motor | Por qué |
|---|---|---|
| Inscribir sin sobrecupo ni choques | Oracle | Transacciones, restricciones y bloqueos |
| Relacionar 13 entidades | Oracle | Claves foráneas y datos sin duplicar |
| Mostrar la cartola completa | MongoDB | Un documento por estudiante, sin unir ocho tablas |

### El documento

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

### Sincronización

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

### El costo de tener dos bases

- MongoDB queda atrasado hasta la siguiente sincronización.
- No borra en MongoDB los estudiantes eliminados en Oracle.
- Solo copia `estudiantes`: la auditoría y la bitácora reales viven en Oracle.
- Con 1.000 estudiantes, Oracle solo bastaría. La segunda base se justifica si las lecturas de cartola crecen mucho más que las inscripciones.

## Errores corregidos, límites y próximos pasos

### Errores encontrados al revisar la entrega

| Error | Cómo se corrigió |
|---|---|
| Datos: 22 de 150 secciones con más alumnos que su capacidad | Nueva generación de inscripciones |
| Datos: 120 choques de sala y 60 de profesor | Nueva generación de horarios |
| Datos: 3.144 de 4.500 inscripciones fuera de la malla del alumno | Solo se inscriben ramos de la malla |
| Una inscripción anulada seguía ocupando cupo | Las reglas y reportes la excluyen |
| El cierre semestral ponía nota a las anuladas | El cierre las excluye |
| Con `UPDATE` se podía mover a alguien a una sección llena | El trigger también valida actualizaciones |
| Dos sesiones podían tomar el mismo último cupo | `SELECT … FOR UPDATE` sobre la sección y el alumno |
| La bitácora de errores nunca se llenaba | Procedimiento con transacción autónoma |
| La copia a MongoDB repetía a mano la lógica del poblado | Sincronización que lee desde Oracle |
| El script de MongoDB podía escribir en una instalación local | Usa siempre el contenedor |

Las reglas se comprueban con `oracle/pruebas/reglas.sql` y `oracle/pruebas/concurrencia.sh`. Sin el `FOR UPDATE`, la prueba de concurrencia deja dos alumnos en un cupo.

### Límites que siguen

- Los prerrequisitos están en una tabla, pero la inscripción no los exige.
- La malla y los choques de sala o profesor se cumplen en los datos, sin una regla que impida romperlos.
- El periodo `2026-1` está escrito en el código.
- Los reportes salen por `DBMS_OUTPUT`; para una aplicación convendría `SYS_REFCURSOR`.
- La auditoría registra la sentencia, no qué filas cambiaron.

### Próximo paso: comunicación por eventos

Propuesta, **no implementada**: que MongoDB se actualice poco después de cada cambio.

```mermaid
flowchart LR
    T[Trigger en inscripcion] -->|misma transacción| Q[(tabla de eventos)]
    Q --> C[Proceso consumidor]
    C -->|upsert del estudiante| M[(MongoDB)]
    C -->|marca como procesado| Q
```

- El evento se guarda junto con el cambio, así no se pierde.
- Repetir un evento no daña nada, porque se reescribe el documento completo.
- Con mucho volumen se podría pasar a captura de cambios y una cola de mensajes.

### Otras ideas

- Acercar los datos inventados a la realidad usando **totales públicos** del Ministerio de Educación (carreras, distribución por género). Las personas seguirían siendo ficticias.
- Analizar las inscripciones con estadística: demanda por sección y predicción de sobrecupo.

## Versiones

| Versión | Qué es |
|---|---|
| [v1.0.0](https://github.com/miguelpastenm-web/acad-itus-arquitectura-poliglota/releases/tag/v1.0.0) | Proyecto universitario en equipo |
| [v1.1.0](https://github.com/miguelpastenm-web/acad-itus-arquitectura-poliglota/releases/tag/v1.1.0) | Se levanta completo con Docker |
| [v2.0.0](https://github.com/miguelpastenm-web/acad-itus-arquitectura-poliglota/releases/tag/v2.0.0) | Errores corregidos, reglas resistentes a concurrencia y sincronización de Oracle a MongoDB |
| [v2.0.1](https://github.com/miguelpastenm-web/acad-itus-arquitectura-poliglota/releases/tag/v2.0.1) | Documentación en un solo archivo |
