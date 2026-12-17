-- Entrega un documento JSON por estudiante, con la forma que espera MongoDB.
SET PAGESIZE 0 LINESIZE 32767 LONG 1000000 LONGCHUNKSIZE 32767 TRIMSPOOL ON FEEDBACK OFF HEADING OFF
SELECT JSON_OBJECT(
         '_id'             VALUE TO_CHAR(e.run_estudiante),
         'dv'              VALUE e.dv_estudiante,
         'nombres'         VALUE e.nombres,
         'apellidoPaterno' VALUE e.apellido_paterno,
         'apellidoMaterno' VALUE e.apellido_materno,
         'fechaNacimiento' VALUE TO_CHAR(e.fecha_nacimiento, 'YYYY-MM-DD'),
         'carrera'         VALUE JSON_OBJECT('idCarrera' VALUE c.id_carrera, 'nombre' VALUE c.nombre_carrera),
         'inscripciones'   VALUE (
             SELECT JSON_ARRAYAGG(JSON_OBJECT(
                        'idInscripcion'    VALUE i.id_inscripcion,
                        'periodo'          VALUE s.periodo_academico,
                        'idSeccion'        VALUE s.id_seccion,
                        'siglaSeccion'     VALUE s.sigla_seccion,
                        'siglaAsignatura'  VALUE a.sigla_asignatura,
                        'asignatura'       VALUE a.nombre_asignatura,
                        'nota'             VALUE i.nota_final,
                        'estado'           VALUE i.estado_inscripcion,
                        'fechaInscripcion' VALUE TO_CHAR(i.fecha_inscripcion, 'YYYY-MM-DD'))
                    ORDER BY i.id_inscripcion RETURNING CLOB)
             FROM inscripcion i
             JOIN seccion s    ON s.id_seccion = i.id_seccion
             JOIN asignatura a ON a.id_asignatura = s.id_asignatura
             WHERE i.run_estudiante = e.run_estudiante) FORMAT JSON
         RETURNING CLOB)
FROM estudiante e
JOIN carrera c ON c.id_carrera = e.id_carrera
ORDER BY e.run_estudiante;
