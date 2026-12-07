-- =============================================================================
-- PROYECTO: SISTEMA DE GESTION ACADEMICA ITUS
-- SCRIPT: PAQUETE 1 v2 - GESTION DE INSCRIPCIONES (corrige ORA-04091 en carga masiva)
-- CONTENIDO: 1 PACKAGE (2 funciones publicas + 1 procedimiento publico
--            + 1 funcion privada) + 1 COMPOUND TRIGGER
-- CAMBIOS RESPECTO A LA v1:
--   * Nueva funcion publica fn_cupo_maximo (aforo real = menor entre cupos y sala).
--   * Nueva funcion PRIVADA fn_contar_inscritos (solo visible dentro del body).
--   * fn_verificar_cupos ya no usa WHEN OTHERS (no oculta errores reales).
--   * trg_validar_inscripcion pasa a COMPOUND TRIGGER: BEFORE EACH ROW junta las
--     filas nuevas en una coleccion de RECORD y AFTER STATEMENT valida aforo y
--     choque de horario. Asi no consulta inscripcion mientras esta mutando.
-- =============================================================================

-- =============================================================================
-- 1. ESPECIFICACION DEL PACKAGE (CONTRATO PUBLICO)
-- =============================================================================
CREATE OR REPLACE PACKAGE pkg_gestion_inscripciones AS

    -- 1.1 FUNCION CON PARAMETROS: aforo real maximo de una seccion.
    FUNCTION fn_cupo_maximo(p_id_seccion IN NUMBER) RETURN NUMBER;

    -- 1.2 FUNCION CON PARAMETROS (IE2.1.3)
    -- Calcula las vacantes reales disponibles considerando el aforo fisico de la sala.
    FUNCTION fn_verificar_cupos(p_id_seccion IN NUMBER) RETURN NUMBER;

    -- 1.3 PROCEDIMIENTO SIN PARAMETROS (IE2.1.1)
    -- Procesa el cierre semestral regularizando actas pendientes con nota minima 1.0.
    PROCEDURE prc_cierre_semestral;

END pkg_gestion_inscripciones;
/

-- =============================================================================
-- 2. CUERPO DEL PACKAGE (IMPLEMENTACION)
-- =============================================================================
CREATE OR REPLACE PACKAGE BODY pkg_gestion_inscripciones AS

    -- Funcion PRIVADA: no esta en la especificacion, solo se usa dentro del body.
    FUNCTION fn_contar_inscritos(p_id_seccion IN NUMBER) RETURN NUMBER IS
        v_inscritos NUMBER := 0;
    BEGIN
        SELECT COUNT(*)
        INTO v_inscritos
        FROM inscripcion
        WHERE id_seccion = p_id_seccion;

        RETURN v_inscritos;
    END fn_contar_inscritos;

    -- Aforo real: el menor entre los cupos de la seccion y la capacidad fisica de la sala.
    FUNCTION fn_cupo_maximo(p_id_seccion IN NUMBER) RETURN NUMBER IS
        v_cupos_seccion  NUMBER(10) := 0;
        v_capacidad_sala NUMBER(3)  := 0;
    BEGIN
        SELECT s.cupos_seccion, NVL(sa.capacidad, s.cupos_seccion)
        INTO v_cupos_seccion, v_capacidad_sala
        FROM seccion s
        LEFT JOIN sala sa ON s.id_sala = sa.id_sala
        WHERE s.id_seccion = p_id_seccion;

        RETURN LEAST(v_cupos_seccion, v_capacidad_sala);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 0;
    END fn_cupo_maximo;

    -- Vacantes disponibles (nunca negativas).
    FUNCTION fn_verificar_cupos(p_id_seccion IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN GREATEST(fn_cupo_maximo(p_id_seccion) - fn_contar_inscritos(p_id_seccion), 0);
    END fn_verificar_cupos;

    -- Implementacion de prc_cierre_semestral (sin cambios respecto a la v1)
    PROCEDURE prc_cierre_semestral IS
        v_actualizados NUMBER := 0;
    BEGIN
        -- Regularizacion masiva de notas pendientes a 1.0
        UPDATE inscripcion
        SET nota_final = 1.0
        WHERE nota_final IS NULL
          AND id_seccion IN (
              SELECT id_seccion FROM seccion WHERE periodo_academico = '2026-1'
          );

        v_actualizados := SQL%ROWCOUNT;
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('>>> Cierre semestral completado.');
        DBMS_OUTPUT.PUT_LINE('    Notas regularizadas a 1.0: ' || v_actualizados);
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            DBMS_OUTPUT.PUT_LINE('Error en prc_cierre_semestral: ' || SQLERRM);
    END prc_cierre_semestral;

END pkg_gestion_inscripciones;
/

-- =============================================================================
-- 3. COMPOUND TRIGGER (filas + sentencia) - IE2.3.1
-- BEFORE EACH ROW  : completa la fecha y guarda la fila nueva en un RECORD.
-- AFTER STATEMENT  : con la tabla ya no mutante, valida aforo y choque de horario.
-- Si alguna fila falla, RAISE_APPLICATION_ERROR revierte TODA la sentencia.
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_validar_inscripcion
FOR INSERT ON inscripcion
COMPOUND TRIGGER

    -- Tipo compuesto explicito: RECORD + coleccion de RECORD
    TYPE t_reg_nueva IS RECORD (
        run_estudiante inscripcion.run_estudiante%TYPE,
        id_seccion     inscripcion.id_seccion%TYPE
    );
    TYPE t_lista_nuevas IS TABLE OF t_reg_nueva INDEX BY PLS_INTEGER;

    g_nuevas t_lista_nuevas;

    BEFORE EACH ROW IS
        v_reg t_reg_nueva;
    BEGIN
        -- Asignar fecha del sistema si viene nula
        IF :NEW.fecha_inscripcion IS NULL THEN
            :NEW.fecha_inscripcion := SYSDATE;
        END IF;

        v_reg.run_estudiante := :NEW.run_estudiante;
        v_reg.id_seccion     := :NEW.id_seccion;
        g_nuevas(g_nuevas.COUNT + 1) := v_reg;
    END BEFORE EACH ROW;

    AFTER STATEMENT IS
        v_run        inscripcion.run_estudiante%TYPE;
        v_seccion    inscripcion.id_seccion%TYPE;
        v_inscritos  NUMBER;
        v_colisiones NUMBER;
        v_duplicadas NUMBER;
    BEGIN
        FOR i IN 1 .. g_nuevas.COUNT LOOP
            v_run     := g_nuevas(i).run_estudiante;
            v_seccion := g_nuevas(i).id_seccion;

            -- Regla 1: aforo fisico (las filas nuevas ya cuentan como inscritas)
            SELECT COUNT(*)
            INTO v_inscritos
            FROM inscripcion
            WHERE id_seccion = v_seccion;

            IF v_inscritos > pkg_gestion_inscripciones.fn_cupo_maximo(v_seccion) THEN
                RAISE_APPLICATION_ERROR(-20001,
                    'Aforo superado: la seccion ' || v_seccion || ' no cuenta con vacantes disponibles.');
            END IF;

            -- Regla 2a: choque con las demas secciones del estudiante (mismo dia y bloque)
            SELECT COUNT(*)
            INTO v_colisiones
            FROM horario h_nueva
            JOIN horario h_existente
              ON h_nueva.dia_semana = h_existente.dia_semana
             AND h_nueva.id_bloque  = h_existente.id_bloque
             AND h_existente.id_seccion <> h_nueva.id_seccion
            JOIN inscripcion i2
              ON h_existente.id_seccion = i2.id_seccion
            WHERE h_nueva.id_seccion = v_seccion
              AND i2.run_estudiante  = v_run;

            -- Regla 2b: misma seccion inscrita dos veces (en la v1 contaba como choque)
            SELECT COUNT(*)
            INTO v_duplicadas
            FROM inscripcion
            WHERE run_estudiante = v_run
              AND id_seccion     = v_seccion;

            IF v_colisiones > 0 OR v_duplicadas > 1 THEN
                RAISE_APPLICATION_ERROR(-20002,
                    'Conflicto de horario: el estudiante RUN ' || v_run || ' ya tiene clases en ese bloque.');
            END IF;
        END LOOP;
    END AFTER STATEMENT;

END trg_validar_inscripcion;
/
