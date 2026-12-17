SET SERVEROUTPUT ON;

DECLARE
    v_id_seccion_ingresada NUMBER := &id_seccion; -- ID de la sección a consultar
    v_sigla_seccion        seccion.sigla_seccion%TYPE;
    v_nombre_asig          asignatura.nombre_asignatura%TYPE;
    v_pos                  NUMBER := 0;

    -- VARRAY de 5 posiciones pre-inicializado para almacenar los RUN
    TYPE t_top5_run IS VARRAY(5) OF estudiante.run_estudiante%TYPE;
    v_top5_run t_top5_run := t_top5_run(NULL, NULL, NULL, NULL, NULL);

    -- Cursor parametrizado: mejores notas de la sección específica
    CURSOR cur_top5_seccion(p_id_seccion NUMBER) IS
        SELECT 
            e.run_estudiante,
            e.nombres || ' ' || e.apellido_paterno AS nombre_completo,
            i.nota_final
        FROM inscripcion i
        JOIN estudiante e ON i.run_estudiante = e.run_estudiante
        WHERE i.id_seccion = p_id_seccion
          AND i.nota_final IS NOT NULL
          AND i.estado_inscripcion <> 'ANULADA'
        ORDER BY i.nota_final DESC;

    ex_sin_alumnos EXCEPTION;

BEGIN
    -- Valida la sección y obtiene su asignatura
    SELECT s.sigla_seccion, a.nombre_asignatura
    INTO v_sigla_seccion, v_nombre_asig
    FROM seccion s
    JOIN asignatura a ON s.id_asignatura = a.id_asignatura
    WHERE s.id_seccion = v_id_seccion_ingresada;

    DBMS_OUTPUT.PUT_LINE('======================================================================');
    DBMS_OUTPUT.PUT_LINE('TOP 5 ALUMNOS - SECCIÓN: ' || v_sigla_seccion || ' (' || v_nombre_asig || ')');
    DBMS_OUTPUT.PUT_LINE('======================================================================');

    -- Poblado del VARRAY con los RUN de los mejores alumnos de la sección
    FOR reg IN cur_top5_seccion(v_id_seccion_ingresada) LOOP
        v_pos := v_pos + 1;
        v_top5_run(v_pos) := reg.run_estudiante;

        DBMS_OUTPUT.PUT_LINE('Puesto ' || v_pos || ': RUN ' || reg.run_estudiante || 
                             ' - ' || reg.nombre_completo || ' | Nota: ' || reg.nota_final);

        EXIT WHEN v_pos = 5;
    END LOOP;

    IF v_pos = 0 THEN
        RAISE ex_sin_alumnos;
    END IF;

    -- Verificación de los RUNs almacenado en el Varray
    DBMS_OUTPUT.PUT_LINE('----------------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('RUNs almacenados en memoria (VARRAY):');
    FOR i IN 1 .. v_pos LOOP
        DBMS_OUTPUT.PUT_LINE('v_top5_run(' || i || ') => ' || v_top5_run(i));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('======================================================================');

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('[ERROR]: La sección con ID ' || v_id_seccion_ingresada || ' no existe.');
    WHEN ex_sin_alumnos THEN
        DBMS_OUTPUT.PUT_LINE('[ALERTA]: La sección no tiene estudiantes con nota registrada.');
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('[ERROR]: ' || SQLERRM);
END;