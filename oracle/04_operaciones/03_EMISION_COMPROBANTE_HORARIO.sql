SET SERVEROUTPUT ON;

DECLARE
    v_run_ingresado  NUMBER := &run_estudiante; -- Ej: 11111111, 22222222, 16161616, 20007391
    v_nombre_alumno  VARCHAR2(150);
    v_nombre_carrera VARCHAR2(100);
    v_total_ramos    NUMBER := 0;
    v_total_bloques  NUMBER := 0;

    -- VARRAY: Catálogo de días hábiles en memoria
    TYPE t_dias_semana IS VARRAY(7) OF VARCHAR2(15);
    v_dias t_dias_semana := t_dias_semana(
        'Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'
    );

    -- Cursor: Asignaturas inscritas por el estudiante
    CURSOR cur_ramos(p_run NUMBER) IS
        SELECT 
            s.id_seccion,
            a.sigla_asignatura,
            a.nombre_asignatura,
            s.sigla_seccion,
            sa.sigla_sala,
            p.nombres || ' ' || p.apellido_paterno AS docente
        FROM inscripcion i
        JOIN seccion s     ON i.id_seccion = s.id_seccion
        JOIN asignatura a  ON s.id_asignatura = a.id_asignatura
        JOIN sala sa       ON s.id_sala = sa.id_sala
        JOIN profesor p    ON s.id_profesor = p.run_profesor
        WHERE i.run_estudiante = p_run
          AND s.periodo_academico = '2026-1'
          AND i.estado_inscripcion <> 'ANULADA'
        ORDER BY a.sigla_asignatura;

    -- Cursor: Bloques horarios de la sección actual
    CURSOR cur_horarios(p_id_seccion NUMBER) IS
        SELECT 
            h.dia_semana,
            bh.hora_inicio || ' a ' || bh.hora_termino AS horas
        FROM horario h
        JOIN bloque_horario bh ON h.id_bloque = bh.id_bloque
        WHERE h.id_seccion = p_id_seccion
        ORDER BY h.dia_semana, bh.hora_inicio;

    -- Excepción de negocio
    ex_sin_ramos EXCEPTION;

BEGIN
    -- Si el RUN no existe, salta nativamente a NO_DATA_FOUND
    SELECT 
        e.nombres || ' ' || e.apellido_paterno || ' ' || NVL(e.apellido_materno, ''),
        c.nombre_carrera
    INTO 
        v_nombre_alumno,
        v_nombre_carrera
    FROM estudiante e
    JOIN carrera c ON e.id_carrera = c.id_carrera
    WHERE e.run_estudiante = v_run_ingresado;

    DBMS_OUTPUT.PUT_LINE('======================================================================');
    DBMS_OUTPUT.PUT_LINE('ITUS - COMPROBANTE OFICIAL DE TOMA DE RAMOS (2026-1)');
    DBMS_OUTPUT.PUT_LINE('Estudiante: ' || v_nombre_alumno || ' | RUN: ' || v_run_ingresado);
    DBMS_OUTPUT.PUT_LINE('Carrera   : ' || v_nombre_carrera);
    DBMS_OUTPUT.PUT_LINE('======================================================================');

    -- Recorre los ramos tomados
    FOR reg_ramo IN cur_ramos(v_run_ingresado) LOOP
        v_total_ramos := v_total_ramos + 1;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || '[' || reg_ramo.sigla_asignatura || '] ' || 
                             reg_ramo.nombre_asignatura || ' (Sección: ' || reg_ramo.sigla_seccion || ')');
        DBMS_OUTPUT.PUT_LINE('Docente: ' || reg_ramo.docente || ' | Sala: ' || reg_ramo.sigla_sala);
        DBMS_OUTPUT.PUT_LINE('Horarios:');

        -- Recorre los módulos y traduce el día usando el VARRAY)
        FOR reg_h IN cur_horarios(reg_ramo.id_seccion) LOOP
            v_total_bloques := v_total_bloques + 1;

            -- Mapeo directo: número -> nombre del día desde el VARRAY
            DBMS_OUTPUT.PUT_LINE('  - ' || v_dias(reg_h.dia_semana) || ' de ' || reg_h.horas);
        END LOOP;
    END LOOP;

    -- Validación de regla de negocio
    IF v_total_ramos = 0 THEN
        RAISE ex_sin_ramos;
    END IF;

    DBMS_OUTPUT.PUT_LINE('----------------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total de asignaturas confirmadas : ' || v_total_ramos);
    DBMS_OUTPUT.PUT_LINE('Total de módulos de clase semanales : ' || v_total_bloques);

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('[ERROR]: El estudiante con RUN ' || v_run_ingresado || ' no existe en ITUS.');
    WHEN ex_sin_ramos THEN
        DBMS_OUTPUT.PUT_LINE('[ALERTA]: El estudiante ' || v_nombre_alumno || ' no registra ramos inscritos para el periodo 2026-1.');
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('[ERROR NO CONTROLADO ' || SQLCODE || ']: ' || SQLERRM);
END;