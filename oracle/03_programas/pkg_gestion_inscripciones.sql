-- =============================================================================
-- PROYECTO: SISTEMA DE GESTION ACADEMICA ITUS
-- PAQUETE: GESTION DE INSCRIPCIONES + COMPOUND TRIGGER DE VALIDACION
-- Reglas: aforo real = menor entre cupos y sala; sin choques de horario; las
-- inscripciones ANULADAS no ocupan cupo ni reciben nota; cada rechazo queda en
-- bitacora_errores.
-- =============================================================================

CREATE OR REPLACE PACKAGE pkg_gestion_inscripciones AS
    FUNCTION fn_cupo_maximo(p_id_seccion IN NUMBER) RETURN NUMBER;
    FUNCTION fn_verificar_cupos(p_id_seccion IN NUMBER) RETURN NUMBER;
    PROCEDURE prc_registrar_error(p_run IN NUMBER, p_id_seccion IN NUMBER, p_mensaje IN VARCHAR2);
    PROCEDURE prc_cierre_semestral;
END pkg_gestion_inscripciones;
/

CREATE OR REPLACE PACKAGE BODY pkg_gestion_inscripciones AS

    -- Privada: solo cuentan las inscripciones que no están anuladas.
    FUNCTION fn_contar_inscritos(p_id_seccion IN NUMBER) RETURN NUMBER IS
        v_inscritos NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_inscritos
        FROM inscripcion
        WHERE id_seccion = p_id_seccion
          AND estado_inscripcion <> 'ANULADA';
        RETURN v_inscritos;
    END fn_contar_inscritos;

    FUNCTION fn_cupo_maximo(p_id_seccion IN NUMBER) RETURN NUMBER IS
        v_maximo NUMBER;
    BEGIN
        SELECT LEAST(s.cupos_seccion, sa.capacidad) INTO v_maximo
        FROM seccion s
        JOIN sala sa ON sa.id_sala = s.id_sala
        WHERE s.id_seccion = p_id_seccion;
        RETURN v_maximo;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 0;
    END fn_cupo_maximo;

    FUNCTION fn_verificar_cupos(p_id_seccion IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN GREATEST(fn_cupo_maximo(p_id_seccion) - fn_contar_inscritos(p_id_seccion), 0);
    END fn_verificar_cupos;

    -- Transacción autónoma: el registro se conserva aunque la inscripción se revierta.
    PROCEDURE prc_registrar_error(p_run IN NUMBER, p_id_seccion IN NUMBER, p_mensaje IN VARCHAR2) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
    BEGIN
        INSERT INTO bitacora_errores (run_estudiante, id_seccion, mensaje_error)
        VALUES (p_run, p_id_seccion, SUBSTR(p_mensaje, 1, 400));
        COMMIT;
    END prc_registrar_error;

    PROCEDURE prc_cierre_semestral IS
    BEGIN
        UPDATE inscripcion
        SET nota_final = 1.0
        WHERE nota_final IS NULL
          AND estado_inscripcion <> 'ANULADA'
          AND id_seccion IN (SELECT id_seccion FROM seccion WHERE periodo_academico = '2026-1');

        DBMS_OUTPUT.PUT_LINE('>>> Cierre semestral completado.');
        DBMS_OUTPUT.PUT_LINE('    Notas regularizadas a 1.0: ' || SQL%ROWCOUNT);
        COMMIT;
    END prc_cierre_semestral;

END pkg_gestion_inscripciones;
/

-- =============================================================================
-- COMPOUND TRIGGER
-- BEFORE EACH ROW  : guarda las filas que pasan a ocupar un cupo.
-- AFTER STATEMENT  : con la tabla ya no mutante, bloquea la sección y el alumno
--                    (dos sesiones no pueden tomar el último cupo a la vez) y valida.
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_validar_inscripcion
FOR INSERT OR UPDATE OF run_estudiante, id_seccion, estado_inscripcion ON inscripcion
COMPOUND TRIGGER

    TYPE t_reg_nueva IS RECORD (
        run_estudiante inscripcion.run_estudiante%TYPE,
        id_seccion     inscripcion.id_seccion%TYPE
    );
    TYPE t_lista_nuevas IS TABLE OF t_reg_nueva INDEX BY PLS_INTEGER;
    g_nuevas t_lista_nuevas;

    BEFORE EACH ROW IS
        v_reg t_reg_nueva;
    BEGIN
        IF INSERTING AND :NEW.fecha_inscripcion IS NULL THEN
            :NEW.fecha_inscripcion := SYSDATE;
        END IF;

        IF :NEW.estado_inscripcion <> 'ANULADA'
           AND (INSERTING
                OR :OLD.estado_inscripcion = 'ANULADA'
                OR :OLD.id_seccion <> :NEW.id_seccion
                OR :OLD.run_estudiante <> :NEW.run_estudiante) THEN
            v_reg.run_estudiante := :NEW.run_estudiante;
            v_reg.id_seccion     := :NEW.id_seccion;
            g_nuevas(g_nuevas.COUNT + 1) := v_reg;
        END IF;
    END BEFORE EACH ROW;

    AFTER STATEMENT IS
        v_bloqueo    NUMBER;
        v_inscritos  NUMBER;
        v_colisiones NUMBER;

        PROCEDURE rechazar(p_codigo NUMBER, p_reg t_reg_nueva, p_mensaje VARCHAR2) IS
        BEGIN
            pkg_gestion_inscripciones.prc_registrar_error(p_reg.run_estudiante, p_reg.id_seccion, p_mensaje);
            RAISE_APPLICATION_ERROR(p_codigo, p_mensaje);
        END rechazar;
    BEGIN
        FOR i IN 1 .. g_nuevas.COUNT LOOP
            SELECT id_seccion INTO v_bloqueo FROM seccion
            WHERE id_seccion = g_nuevas(i).id_seccion FOR UPDATE;
            SELECT run_estudiante INTO v_bloqueo FROM estudiante
            WHERE run_estudiante = g_nuevas(i).run_estudiante FOR UPDATE;

            -- Regla 1: aforo (las filas nuevas ya cuentan como inscritas)
            SELECT COUNT(*) INTO v_inscritos
            FROM inscripcion
            WHERE id_seccion = g_nuevas(i).id_seccion
              AND estado_inscripcion <> 'ANULADA';

            IF v_inscritos > pkg_gestion_inscripciones.fn_cupo_maximo(g_nuevas(i).id_seccion) THEN
                rechazar(-20001, g_nuevas(i),
                    'Aforo superado: la seccion ' || g_nuevas(i).id_seccion || ' no cuenta con vacantes disponibles.');
            END IF;

            -- Regla 2: choque con otra sección del mismo periodo (mismo día y bloque)
            SELECT COUNT(*) INTO v_colisiones
            FROM inscripcion i2
            JOIN seccion s2 ON s2.id_seccion = i2.id_seccion
            JOIN seccion s1 ON s1.id_seccion = g_nuevas(i).id_seccion
                           AND s1.periodo_academico = s2.periodo_academico
            JOIN horario h1 ON h1.id_seccion = s1.id_seccion
            JOIN horario h2 ON h2.id_seccion = s2.id_seccion
                           AND h2.dia_semana = h1.dia_semana AND h2.id_bloque = h1.id_bloque
            WHERE i2.run_estudiante = g_nuevas(i).run_estudiante
              AND i2.estado_inscripcion <> 'ANULADA'
              AND i2.id_seccion <> g_nuevas(i).id_seccion;

            IF v_colisiones > 0 THEN
                rechazar(-20002, g_nuevas(i),
                    'Conflicto de horario: el estudiante RUN ' || g_nuevas(i).run_estudiante || ' ya tiene clases en ese bloque.');
            END IF;
        END LOOP;
    END AFTER STATEMENT;
END trg_validar_inscripcion;
/
