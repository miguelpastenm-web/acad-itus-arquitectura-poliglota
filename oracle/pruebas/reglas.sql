-- Comprueba la coherencia de los datos y las reglas de inscripción.
-- Cada línea termina en OK o FALLA. El cierre semestral hace COMMIT: después conviene reconstruir.
SET SERVEROUTPUT ON FEEDBACK OFF
DECLARE
    PROCEDURE revisar(p_nombre VARCHAR2, p_ok BOOLEAN) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD(p_nombre, 62, '.') || CASE WHEN p_ok THEN 'OK' ELSE 'FALLA' END);
    END revisar;
    PROCEDURE cero(p_nombre VARCHAR2, p_consulta VARCHAR2) IS
        v_n NUMBER;
    BEGIN
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM (' || p_consulta || ')' INTO v_n;
        revisar(p_nombre || ' (' || v_n || ')', v_n = 0);
    END cero;
BEGIN
    cero('secciones sobre su aforo',
        'SELECT id_seccion FROM inscripcion WHERE estado_inscripcion <> ''ANULADA'' GROUP BY id_seccion
         HAVING COUNT(*) > pkg_gestion_inscripciones.fn_cupo_maximo(id_seccion)');
    cero('estudiantes con choque de horario',
        'SELECT i.run_estudiante FROM inscripcion i JOIN horario h ON h.id_seccion = i.id_seccion
         GROUP BY i.run_estudiante, h.dia_semana, h.id_bloque HAVING COUNT(*) > 1');
    cero('salas con dos clases a la vez',
        'SELECT 1 FROM horario h JOIN seccion s ON s.id_seccion = h.id_seccion
         GROUP BY s.id_sala, s.periodo_academico, h.dia_semana, h.id_bloque HAVING COUNT(*) > 1');
    cero('profesores con dos clases a la vez',
        'SELECT 1 FROM horario h JOIN seccion s ON s.id_seccion = h.id_seccion
         GROUP BY s.id_profesor, s.periodo_academico, h.dia_semana, h.id_bloque HAVING COUNT(*) > 1');
    cero('inscripciones fuera de la malla del estudiante',
        'SELECT 1 FROM inscripcion i JOIN estudiante e ON e.run_estudiante = i.run_estudiante
         JOIN seccion s ON s.id_seccion = i.id_seccion
         WHERE NOT EXISTS (SELECT 1 FROM malla_curricular m
                           WHERE m.id_carrera = e.id_carrera AND m.id_asignatura = s.id_asignatura)');
END;
/

DECLARE
    v_sec NUMBER; v_llena NUMBER; v_run NUMBER; v_antes NUMBER; v_errores NUMBER; v_despues NUMBER;
    PROCEDURE revisar(p_nombre VARCHAR2, p_ok BOOLEAN) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD(p_nombre, 62, '.') || CASE WHEN p_ok THEN 'OK' ELSE 'FALLA' END);
    END revisar;
BEGIN
    SELECT id_seccion, run_estudiante INTO v_sec, v_run FROM inscripcion WHERE id_inscripcion = 1;
    v_antes := pkg_gestion_inscripciones.fn_verificar_cupos(v_sec);
    UPDATE inscripcion SET estado_inscripcion = 'ANULADA' WHERE id_inscripcion = 1;
    revisar('anular una inscripcion libera un cupo',
            pkg_gestion_inscripciones.fn_verificar_cupos(v_sec) = v_antes + 1);

    -- Se llena una sección en la que el estudiante no está, bajando su cupo.
    SELECT MIN(id_seccion) INTO v_llena FROM seccion
    WHERE id_seccion NOT IN (SELECT id_seccion FROM inscripcion WHERE run_estudiante = v_run);
    UPDATE seccion SET cupos_seccion =
        (SELECT COUNT(*) FROM inscripcion WHERE id_seccion = v_llena AND estado_inscripcion <> 'ANULADA')
    WHERE id_seccion = v_llena;
    SELECT COUNT(*) INTO v_errores FROM bitacora_errores;
    BEGIN
        UPDATE inscripcion SET id_seccion = v_llena, estado_inscripcion = 'CONFIRMADA' WHERE id_inscripcion = 1;
        revisar('mover con UPDATE a una seccion llena se rechaza', FALSE);
    EXCEPTION
        WHEN OTHERS THEN
            revisar('mover con UPDATE a una seccion llena se rechaza', SQLCODE = -20001);
    END;
    SELECT COUNT(*) INTO v_despues FROM bitacora_errores;
    revisar('el rechazo queda en bitacora_errores', v_despues = v_errores + 1);
    ROLLBACK;
END;
/

UPDATE inscripcion SET estado_inscripcion = 'ANULADA'
WHERE id_inscripcion = (SELECT MIN(id_inscripcion) FROM inscripcion WHERE nota_final IS NULL);
COMMIT;
BEGIN pkg_gestion_inscripciones.prc_cierre_semestral; END;
/
DECLARE
    v_n NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_n FROM inscripcion WHERE estado_inscripcion = 'ANULADA' AND nota_final IS NOT NULL;
    DBMS_OUTPUT.PUT_LINE(RPAD('el cierre semestral no califica anuladas', 62, '.') || CASE WHEN v_n = 0 THEN 'OK' ELSE 'FALLA' END);
END;
/
