# Errores corregidos, límites y próximos pasos

## Errores encontrados al revisar la entrega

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

## Límites que siguen

- Los prerrequisitos están en una tabla, pero la inscripción no los exige.
- La malla y los choques de sala o profesor se cumplen en los datos, sin una regla que impida romperlos.
- El periodo `2026-1` está escrito en el código.
- Los reportes salen por `DBMS_OUTPUT`; para una aplicación convendría `SYS_REFCURSOR`.
- La auditoría registra la sentencia, no qué filas cambiaron.

## Próximo paso: comunicación por eventos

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

## Otras ideas

- Acercar los datos inventados a la realidad usando **totales públicos** del Ministerio de Educación (carreras, distribución por género). Las personas seguirían siendo ficticias.
- Analizar las inscripciones con estadística: demanda por sección y predicción de sobrecupo.
