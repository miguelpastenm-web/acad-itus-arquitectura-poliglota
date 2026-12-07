-- =============================================================================
-- ITUS: AMPLIACIÓN DEL MODELO RELACIONAL Y AUDITORÍA
-- =============================================================================

ALTER SESSION SET CURRENT_SCHEMA = USER_UNIVERSIDAD;

-- 1. Tabla de prerrequisitos (Dependencias curriculares de la malla)
CREATE TABLE prerrequisito (
    id_asignatura     NUMBER(10) NOT NULL,
    id_asignatura_req NUMBER(10) NOT NULL,
    CONSTRAINT PK_PRERREQUISITO PRIMARY KEY (id_asignatura, id_asignatura_req),
    CONSTRAINT FK_PRERREQ_ASIG FOREIGN KEY (id_asignatura) REFERENCES asignatura(id_asignatura),
    CONSTRAINT FK_PRERREQ_REQ FOREIGN KEY (id_asignatura_req) REFERENCES asignatura(id_asignatura)
);

-- 2. Poblado de 14 dependencias curriculares oficiales
INSERT INTO prerrequisito (id_asignatura, id_asignatura_req)
WITH dependencias AS (
    -- Ciencias Básicas y Matemáticas
    SELECT 'MAT1201' AS ramo, 'MAT1101' AS requisito FROM dual UNION ALL
    SELECT 'MAT2201', 'MAT1201' FROM dual UNION ALL
    SELECT 'MAT2101', 'MAT1101' FROM dual UNION ALL
    SELECT 'FIS1201', 'FIS1101' FROM dual UNION ALL
    -- Informática y Software
    SELECT 'INF1201', 'INF1101' FROM dual UNION ALL
    SELECT 'INF2101', 'INF1201' FROM dual UNION ALL
    SELECT 'INF2201', 'INF1101' FROM dual UNION ALL
    SELECT 'INF2301', 'INF2201' FROM dual UNION ALL
    SELECT 'INF3101', 'INF2101' FROM dual UNION ALL
    SELECT 'INF3201', 'INF3101' FROM dual UNION ALL
    SELECT 'INF4301', 'INF4201' FROM dual UNION ALL
    -- Negocios y Finanzas
    SELECT 'CON1201', 'CON1101' FROM dual UNION ALL
    SELECT 'FIN3101', 'FIN2101' FROM dual UNION ALL
    SELECT 'ECO1201', 'ECO1101' FROM dual
)
SELECT 
    a_destino.id_asignatura,
    a_origen.id_asignatura
FROM dependencias d
JOIN asignatura a_destino ON a_destino.sigla_asignatura = d.ramo
JOIN asignatura a_origen  ON a_origen.sigla_asignatura = d.requisito;

COMMIT;

-- 3. Tabla de auditoría para registro de incidentes y fallos transaccionales
CREATE TABLE bitacora_errores (
    id_error       NUMBER(10) GENERATED ALWAYS AS IDENTITY,
    run_estudiante NUMBER(8),
    id_seccion     NUMBER(10),
    mensaje_error  VARCHAR2(400) NOT NULL,
    fecha_error    TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT PK_BITACORA PRIMARY KEY (id_error),
    CONSTRAINT FK_BITACORA_EST FOREIGN KEY (run_estudiante) REFERENCES estudiante(run_estudiante),
    CONSTRAINT FK_BITACORA_SEC FOREIGN KEY (id_seccion) REFERENCES seccion(id_seccion)
);

-- 4. Modificación de ciclo de vida de la inscripción (sin borrado físico)
ALTER TABLE inscripcion ADD estado_inscripcion VARCHAR2(20) DEFAULT 'CONFIRMADA' NOT NULL;
ALTER TABLE inscripcion ADD CONSTRAINT CK_INS_ESTADO CHECK (estado_inscripcion IN ('CONFIRMADA', 'ANULADA', 'PENDIENTE'));