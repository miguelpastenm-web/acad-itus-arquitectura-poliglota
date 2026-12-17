# Requerimientos

## El problema

ITUS administra 15 carreras, 1.000 estudiantes, 60 profesores y 150 secciones por periodo. En pocos días de toma de ramos se concentran unas 4.500 inscripciones. Las validaciones dependían de la aplicación cliente y de planillas: el comprobante de horario podía tardar hasta 48 horas, y cada aplicación debía repetir las mismas reglas.

## Necesidades y cómo se resuelven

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

## Reglas de negocio

- El aforo real de una sección es el menor entre sus cupos y la capacidad de la sala.
- Un estudiante no puede tener dos clases el mismo día y bloque.
- Una inscripción no se borra: pasa a `ANULADA`, y entonces no ocupa cupo ni recibe nota.
- Las notas van de 1,0 a 7,0.
- Un estudiante inscribe ramos de la malla de su carrera (se cumple en los datos; ver [límites](04_evolucion.md)).
