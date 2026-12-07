-- =============================================================================
-- PROYECTO: SISTEMA DE GESTION ACADEMICA ITUS
-- SCRIPT: PAQUETE 2 - REPORTES ACADEMICOS (version del Informe II: fn_formatear_dia privada)
-- CONTENIDO: 1 PACKAGE (1 Funcion + 1 Procedimiento) + 1 TRIGGER ASOCIADO
-- =============================================================================

-- =============================================================================
-- 1. ESPECIFICACION DEL PACKAGE (CONTRATO PUBLICO)
-- =============================================================================
CREATE OR REPLACE PACKAGE pkg_reportes_academicos AS

    -- 1.1 FUNCION SIN PARAMETROS (IE2.1.3)
    -- Retorna el total consolidado de matriculas activas en el periodo vigente.
    FUNCTION fn_total_matriculas_activas RETURN NUMBER;

    -- 1.2 PROCEDIMIENTO CON PARAMETROS (IE2.1.1)
    -- Genera la cartola completa de horarios de los alumnos de una carrera.
    PROCEDURE prc_reporte_horarios_carrera(p_id_carrera IN NUMBER);

END pkg_reportes_academicos;
/

-- =============================================================================
-- 2. CUERPO DEL PACKAGE (IMPLEMENTACION)
-- =============================================================================
CREATE OR REPLACE PACKAGE BODY pkg_reportes_academicos AS

    FUNCTION fn_formatear_dia(p_dia IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE p_dia
            WHEN 1 THEN 'Lunes'
            WHEN 2 THEN 'Martes'
            WHEN 3 THEN 'Miercoles'
            WHEN 4 THEN 'Jueves'
            WHEN 5 THEN 'Viernes'
            WHEN 6 THEN 'Sabado'
            WHEN 7 THEN 'Domingo'
            ELSE 'Dia invalido'
        END;
    END fn_formatear_dia;

    FUNCTION fn_total_matriculas_activas RETURN NUMBER IS
        v_total NUMBER := 0;
    BEGIN
        SELECT COUNT(*)
        INTO v_total
        FROM inscripcion i
        JOIN seccion s ON i.id_seccion = s.id_seccion
        WHERE s.periodo_academico = '2026-1';

        RETURN v_total;
    EXCEPTION
        WHEN OTHERS THEN
            RETURN 0;
    END fn_total_matriculas_activas;

    PROCEDURE prc_reporte_horarios_carrera(p_id_carrera IN NUMBER) IS
        v_nombre_carrera VARCHAR2(100);

        CURSOR c_alumnos IS
            SELECT e.run_estudiante AS run,
                   e.nombres || ' ' || e.apellido_paterno || ' ' || NVL(e.apellido_materno, '') AS nom_completo
            FROM estudiante e
            WHERE e.id_carrera = p_id_carrera
            ORDER BY e.apellido_paterno, e.run_estudiante;

        CURSOR c_bloques(p_run NUMBER) IS
            SELECT a.sigla_asignatura,
                   s.sigla_seccion,
                   h.dia_semana,
                   bh.hora_inicio,
                   bh.hora_termino
            FROM inscripcion i
            JOIN seccion s         ON i.id_seccion = s.id_seccion
            JOIN asignatura a      ON s.id_asignatura = a.id_asignatura
            JOIN horario h         ON s.id_seccion = h.id_seccion
            JOIN bloque_horario bh ON h.id_bloque = bh.id_bloque
            WHERE i.run_estudiante = p_run
            ORDER BY h.dia_semana, bh.hora_inicio;
    BEGIN
        SELECT nombre_carrera INTO v_nombre_carrera
        FROM carrera WHERE id_carrera = p_id_carrera;

        DBMS_OUTPUT.PUT_LINE('================================================================================');
        DBMS_OUTPUT.PUT_LINE('REPORTE DE HORARIOS - CARRERA: ' || UPPER(v_nombre_carrera));
        DBMS_OUTPUT.PUT_LINE('================================================================================');

        FOR al IN c_alumnos LOOP
            DBMS_OUTPUT.PUT_LINE(al.run || ' | ' || al.nom_completo);
            FOR bl IN c_bloques(al.run) LOOP
                DBMS_OUTPUT.PUT_LINE('   -> ' || bl.sigla_asignatura || ' (' || bl.sigla_seccion || ') - ' ||
                                     fn_formatear_dia(bl.dia_semana) || ' ' ||
                                     bl.hora_inicio || ' - ' || bl.hora_termino);
            END LOOP;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('================================================================================');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Error: La carrera con ID ' || p_id_carrera || ' no existe.');
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Error en prc_reporte_horarios_carrera: ' || SQLERRM);
    END prc_reporte_horarios_carrera;

END pkg_reportes_academicos;
/

-- =============================================================================
-- 3. TABLA DESTINO DE AUDITORIA (se crea si no existe)
-- =============================================================================
BEGIN
    EXECUTE IMMEDIATE '
        CREATE TABLE auditoria_inscripcion (
            id_auditoria   NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
            fecha_evento   DATE DEFAULT SYSDATE NOT NULL,
            usuario_db     VARCHAR2(30) NOT NULL,
            operacion_dml  VARCHAR2(20) NOT NULL,
            tabla_afectada VARCHAR2(30) DEFAULT ''INSCRIPCION''
        )';
EXCEPTION
    WHEN OTHERS THEN
        NULL; -- La tabla ya existe
END;
/

-- =============================================================================
-- 4. TRIGGER ASOCIADO A NIVEL DE SENTENCIA (IE2.3.1)
-- Audita sentencias DML (INSERT, UPDATE, DELETE) registrando el evento en otra tabla.
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_auditoria_inscripcion
AFTER INSERT OR UPDATE OR DELETE ON inscripcion
DECLARE
    v_tipo_operacion VARCHAR2(20);
BEGIN
    -- Detectar la operacion DML ejecutada mediante predicados condicionales
    IF INSERTING THEN
        v_tipo_operacion := 'INSERT';
    ELSIF UPDATING THEN
        v_tipo_operacion := 'UPDATE';
    ELSIF DELETING THEN
        v_tipo_operacion := 'DELETE';
    END IF;

    -- Registrar el evento en la tabla destino de auditoria
    INSERT INTO auditoria_inscripcion (
        fecha_evento,
        usuario_db,
        operacion_dml,
        tabla_afectada
    ) VALUES (
        SYSDATE,
        USER,
        v_tipo_operacion,
        'INSCRIPCION'
    );
END;
/
