-- =============================================================================
-- PROYECTO: SISTEMA DE GESTION ACADEMICA ITUS
-- SCRIPT: PAQUETE 1 - GESTION DE INSCRIPCIONES
-- CONTENIDO: 1 PACKAGE (1 Funcion + 1 Procedimiento) + 1 TRIGGER ASOCIADO
-- =============================================================================

-- =============================================================================
-- 1. ESPECIFICACION DEL PACKAGE (CONTRATO PUBLICO)
-- =============================================================================
CREATE OR REPLACE PACKAGE pkg_gestion_inscripciones AS

    -- 1.1 FUNCION CON PARAMETROS (IE2.1.3)
    -- Calcula las vacantes reales disponibles considerando el aforo fisico de la sala.
    FUNCTION fn_verificar_cupos(p_id_seccion IN NUMBER) RETURN NUMBER;

    -- 1.2 PROCEDIMIENTO SIN PARAMETROS (IE2.1.1)
    -- Procesa el cierre semestral regularizando actas pendientes con nota minima 1.0.
    PROCEDURE prc_cierre_semestral;

END pkg_gestion_inscripciones;
/

-- =============================================================================
-- 2. CUERPO DEL PACKAGE (IMPLEMENTACION)
-- =============================================================================
CREATE OR REPLACE PACKAGE BODY pkg_gestion_inscripciones AS

    -- Implementacion de fn_verificar_cupos
    FUNCTION fn_verificar_cupos(p_id_seccion IN NUMBER) RETURN NUMBER IS
        v_cupos_seccion  NUMBER(10) := 0;
        v_capacidad_sala NUMBER(3)  := 0;
        v_inscritos      NUMBER(10) := 0;
        v_cupo_maximo    NUMBER(10) := 0;
        v_vacantes       NUMBER(10) := 0;
    BEGIN
        -- Obtener cupos teoricos y capacidad fisica de la sala
        SELECT s.cupos_seccion, NVL(sa.capacidad, s.cupos_seccion)
        INTO v_cupos_seccion, v_capacidad_sala
        FROM seccion s
        LEFT JOIN sala sa ON s.id_sala = sa.id_sala
        WHERE s.id_seccion = p_id_seccion;

        -- El aforo maximo real es el menor entre cupos de la seccion y capacidad de la sala
        IF v_cupos_seccion < v_capacidad_sala THEN
            v_cupo_maximo := v_cupos_seccion;
        ELSE
            v_cupo_maximo := v_capacidad_sala;
        END IF;

        -- Contar inscripciones confirmadas en la seccion
        SELECT COUNT(*)
        INTO v_inscritos
        FROM inscripcion
        WHERE id_seccion = p_id_seccion;

        v_vacantes := v_cupo_maximo - v_inscritos;

        IF v_vacantes < 0 THEN
            RETURN 0;
        ELSE
            RETURN v_vacantes;
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 0;
        WHEN OTHERS THEN
            RETURN 0;
    END fn_verificar_cupos;

    -- Implementacion de prc_cierre_semestral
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
-- 3. TRIGGER ASOCIADO A NIVEL DE FILA (IE2.3.1)
-- Intercepta cada intento de matricula para validar vacantes y choques horarios.
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_validar_inscripcion
BEFORE INSERT ON inscripcion
FOR EACH ROW
DECLARE
    v_cupos      NUMBER;
    v_colisiones NUMBER;
BEGIN
    -- Validar aforo fisico consumiendo la funcion del package
    v_cupos := pkg_gestion_inscripciones.fn_verificar_cupos(:NEW.id_seccion);
    IF v_cupos <= 0 THEN
        RAISE_APPLICATION_ERROR(-20001,
            'Aforo superado: la seccion ' || :NEW.id_seccion || ' no cuenta con vacantes disponibles.');
    END IF;

    -- Validar colision horaria del estudiante
    SELECT COUNT(*)
    INTO v_colisiones
    FROM horario h_nueva
    JOIN horario h_existente
      ON h_nueva.dia_semana = h_existente.dia_semana
     AND h_nueva.id_bloque  = h_existente.id_bloque
    JOIN inscripcion i
      ON h_existente.id_seccion = i.id_seccion
    WHERE h_nueva.id_seccion   = :NEW.id_seccion
      AND i.run_estudiante     = :NEW.run_estudiante;

    IF v_colisiones > 0 THEN
        RAISE_APPLICATION_ERROR(-20002,
            'Conflicto de horario: el estudiante RUN ' || :NEW.run_estudiante || ' ya tiene clases en ese bloque.');
    END IF;

    -- Asignar fecha del sistema si viene nula
    IF :NEW.fecha_inscripcion IS NULL THEN
        :NEW.fecha_inscripcion := SYSDATE;
    END IF;
END;
/
