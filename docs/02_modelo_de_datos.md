# Modelo de datos

## Modelo entidad-relación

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

## Normalización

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

## Decisiones discutibles

- El dígito verificador se puede calcular desde el RUN; se guarda por comodidad.
- `sigla_seccion` repite la sigla de la asignatura dentro de un texto.
- El periodo es un texto en `seccion`; con varios periodos convendría una tabla propia.
