-- =============================================================================
-- INSTITUTO TECNOLÓGICO UNIVERSITARIO DE SANTIAGO (ITUS)
-- SCRIPT MAESTRO: DROP + DDL + POBLADO MASIVO
-- PERIODO ACADÉMICO: 2026-1
-- =============================================================================

-- =============================================================================
-- 0. LIMPIEZA TOTAL DE TABLAS
-- =============================================================================
DROP TABLE inscripcion CASCADE CONSTRAINTS;
DROP TABLE horario CASCADE CONSTRAINTS;
DROP TABLE bloque_horario CASCADE CONSTRAINTS;
DROP TABLE seccion CASCADE CONSTRAINTS;
DROP TABLE malla_curricular CASCADE CONSTRAINTS;
DROP TABLE estudiante CASCADE CONSTRAINTS;
DROP TABLE profesor CASCADE CONSTRAINTS;
DROP TABLE sala CASCADE CONSTRAINTS;
DROP TABLE asignatura CASCADE CONSTRAINTS;
DROP TABLE carrera CASCADE CONSTRAINTS;
PURGE RECYCLEBIN;

-- =============================================================================
-- 1. CREACIÓN DE ESTRUCTURAS DE TABLAS (DDL BASE)
-- =============================================================================

CREATE TABLE carrera (
    id_carrera NUMBER(10) GENERATED ALWAYS AS IDENTITY START WITH 100 INCREMENT BY 100,
    nombre_carrera VARCHAR2(100) NOT NULL,
    CONSTRAINT PK_CARRERA PRIMARY KEY (id_carrera),
    CONSTRAINT UK_CARRERA_NOMBRE UNIQUE (nombre_carrera)
);

CREATE TABLE asignatura (
    id_asignatura NUMBER(10) GENERATED ALWAYS AS IDENTITY,
    sigla_asignatura VARCHAR2(10) NOT NULL,
    nombre_asignatura VARCHAR2(100) NOT NULL,
    descripcion VARCHAR2(300),
    CONSTRAINT PK_ASIGNATURA PRIMARY KEY (id_asignatura),
    CONSTRAINT UK_ASIG_SIGLA UNIQUE (sigla_asignatura)
);

CREATE TABLE sala (
    id_sala NUMBER(10) GENERATED ALWAYS AS IDENTITY,
    sigla_sala VARCHAR2(30) NOT NULL,
    capacidad NUMBER(3) NOT NULL,
    CONSTRAINT PK_SALA PRIMARY KEY (id_sala),
    CONSTRAINT UK_SALA_SIGLA UNIQUE (sigla_sala),
    CONSTRAINT CK_SALA_CAPACIDAD CHECK (capacidad > 0)
);

CREATE TABLE profesor (
    run_profesor NUMBER(8) NOT NULL,
    dv_profesor CHAR(1) NOT NULL,
    nombres VARCHAR2(100) NOT NULL,
    apellido_paterno VARCHAR2(80) NOT NULL,
    apellido_materno VARCHAR2(80),
    fecha_nacimiento DATE NOT NULL,
    CONSTRAINT PK_PROFESOR PRIMARY KEY (run_profesor)
);

CREATE TABLE estudiante (
    run_estudiante NUMBER(8) NOT NULL,
    dv_estudiante CHAR(1) NOT NULL,
    nombres VARCHAR2(100) NOT NULL,
    apellido_paterno VARCHAR2(80) NOT NULL,
    apellido_materno VARCHAR2(80),
    fecha_nacimiento DATE NOT NULL,
    id_carrera NUMBER(10) NOT NULL,
    CONSTRAINT PK_ESTUDIANTE PRIMARY KEY (run_estudiante),
    CONSTRAINT FK_ESTUDIANTE_CARRERA FOREIGN KEY (id_carrera) REFERENCES carrera(id_carrera)
);

CREATE TABLE malla_curricular (
    id_malla NUMBER(10) GENERATED ALWAYS AS IDENTITY,
    id_carrera NUMBER(10) NOT NULL,
    id_asignatura NUMBER(10) NOT NULL,
    nivel_semestre NUMBER(2) NOT NULL,
    CONSTRAINT PK_MALLA PRIMARY KEY (id_malla),
    CONSTRAINT FK_MALLA_CARRERA FOREIGN KEY (id_carrera) REFERENCES carrera(id_carrera),
    CONSTRAINT FK_MALLA_ASIG FOREIGN KEY (id_asignatura) REFERENCES asignatura(id_asignatura),
    CONSTRAINT UK_MALLA_CARR_ASIG UNIQUE (id_carrera, id_asignatura)
);

CREATE TABLE seccion (
    id_seccion NUMBER(10) GENERATED ALWAYS AS IDENTITY,
    sigla_seccion VARCHAR2(30) NOT NULL,
    cupos_seccion NUMBER(10) NOT NULL,
    periodo_academico VARCHAR2(10) NOT NULL,
    id_asignatura NUMBER(10) NOT NULL,
    id_profesor NUMBER(8) NOT NULL,
    id_sala NUMBER(10) NOT NULL,
    CONSTRAINT PK_SECCION PRIMARY KEY (id_seccion),
    CONSTRAINT FK_SECCION_ASIG FOREIGN KEY (id_asignatura) REFERENCES asignatura(id_asignatura),
    CONSTRAINT FK_SECCION_PROF FOREIGN KEY (id_profesor) REFERENCES profesor(run_profesor),
    CONSTRAINT FK_SECCION_SALA FOREIGN KEY (id_sala) REFERENCES sala(id_sala),
    CONSTRAINT UK_SEC_SIGLA_PERIODO UNIQUE (sigla_seccion, periodo_academico),
    CONSTRAINT CK_SECCION_CUPOS CHECK (cupos_seccion > 0)
);

CREATE TABLE bloque_horario (
    id_bloque NUMBER(2) NOT NULL,
    hora_inicio VARCHAR2(5) NOT NULL,
    hora_termino VARCHAR2(5) NOT NULL,
    CONSTRAINT PK_BLOQUE PRIMARY KEY (id_bloque)
);

CREATE TABLE horario (
    id_horario NUMBER(10) GENERATED ALWAYS AS IDENTITY,
    id_seccion NUMBER(10) NOT NULL,
    dia_semana NUMBER(1) NOT NULL,
    id_bloque NUMBER(2) NOT NULL,
    CONSTRAINT PK_HORARIO PRIMARY KEY (id_horario),
    CONSTRAINT FK_HORARIO_SECCION FOREIGN KEY (id_seccion) REFERENCES seccion(id_seccion),
    CONSTRAINT FK_HORARIO_BLOQUE FOREIGN KEY (id_bloque) REFERENCES bloque_horario(id_bloque),
    CONSTRAINT CK_DIA_SEMANA CHECK (dia_semana BETWEEN 1 AND 7),
    CONSTRAINT UK_HORARIO_SECCION_DIA_BLOQUE UNIQUE (id_seccion, dia_semana, id_bloque)
);

CREATE TABLE inscripcion (
    id_inscripcion NUMBER(10) GENERATED ALWAYS AS IDENTITY,
    run_estudiante NUMBER(8) NOT NULL,
    id_seccion NUMBER(10) NOT NULL,
    fecha_inscripcion DATE DEFAULT SYSDATE NOT NULL,
    nota_final NUMBER(2,1),
    CONSTRAINT PK_INSCRIPCION PRIMARY KEY (id_inscripcion),
    CONSTRAINT FK_INS_ESTUDIANTE FOREIGN KEY (run_estudiante) REFERENCES estudiante(run_estudiante),
    CONSTRAINT FK_INS_SECCION FOREIGN KEY (id_seccion) REFERENCES seccion(id_seccion),
    CONSTRAINT UK_INS_ESTUDIANTE_SECCION UNIQUE (run_estudiante, id_seccion),
    CONSTRAINT CK_INS_NOTA CHECK (nota_final IS NULL OR (nota_final BETWEEN 1.0 AND 7.0))
);

-- Índice sobre la clave foránea: acelera contar inscritos y evita bloqueos de la tabla hija.
CREATE INDEX ix_inscripcion_seccion ON inscripcion (id_seccion);

-- =============================================================================
-- 2. POBLADO MASIVO
-- =============================================================================

-- 2.1 CARRERAS (15 REGISTROS)
INSERT INTO carrera (nombre_carrera)
SELECT nombre_carrera
FROM (
    SELECT 1 AS orden, 'Ingeniería Civil Informática' AS nombre_carrera FROM dual UNION ALL
    SELECT 2, 'Ingeniería Civil Eléctrica' FROM dual UNION ALL
    SELECT 3, 'Ingeniería Civil Mecánica' FROM dual UNION ALL
    SELECT 4, 'Ingeniería Civil Industrial' FROM dual UNION ALL
    SELECT 5, 'Ingeniería Comercial' FROM dual UNION ALL
    SELECT 6, 'Contador Auditor' FROM dual UNION ALL
    SELECT 7, 'Derecho' FROM dual UNION ALL
    SELECT 8, 'Medicina' FROM dual UNION ALL
    SELECT 9, 'Enfermería' FROM dual UNION ALL
    SELECT 10, 'Psicología' FROM dual UNION ALL
    SELECT 11, 'Arquitectura' FROM dual UNION ALL
    SELECT 12, 'Diseño Gráfico Digital' FROM dual UNION ALL
    SELECT 13, 'Kinesiología' FROM dual UNION ALL
    SELECT 14, 'Odontología' FROM dual UNION ALL
    SELECT 15, 'Medicina Veterinaria' FROM dual
)
ORDER BY orden;

-- 2.2 ASIGNATURAS (120 REGISTROS CON NOMBRE Y DESCRIPCIÓN PROFESIONAL)
INSERT INTO asignatura (sigla_asignatura, nombre_asignatura, descripcion)
SELECT sigla, nombre, descrip
FROM (
    -- Ciencias Básicas y Matemáticas (1-10)
    SELECT 'MAT1101' AS sigla, 'Cálculo Diferencial' AS nombre, 'Límites, continuidad y derivadas con aplicaciones en optimización y modelos científicos' AS descrip FROM dual UNION ALL
    SELECT 'MAT1201', 'Cálculo Integral y Series', 'Integración indefinida y definida, métodos numéricos y series infinitas' FROM dual UNION ALL
    SELECT 'MAT2101', 'Álgebra Lineal y Matrices', 'Espacios vectoriales, transformaciones lineales, determinantes y autovalores' FROM dual UNION ALL
    SELECT 'MAT2201', 'Ecuaciones Diferenciales', 'Modelado matemático mediante ecuaciones ordinarias y transformadas de Laplace' FROM dual UNION ALL
    SELECT 'EST2101', 'Probabilidades y Estadística Inferencial', 'Distribuciones de probabilidad, estimación de parámetros y pruebas de hipótesis' FROM dual UNION ALL
    SELECT 'FIS1101', 'Física Mecánica y Dinámica', 'Cinemática, leyes de Newton, trabajo, energía y dinámica rotacional' FROM dual UNION ALL
    SELECT 'FIS1201', 'Electromagnetismo y Óptica', 'Campos eléctricos, inducción magnética, leyes de Maxwell y ondas ópticas' FROM dual UNION ALL
    SELECT 'FIS2101', 'Termodinámica Clásica', 'Leyes de la termodinámica, entropía, ciclos térmicos y propiedades de fluidos' FROM dual UNION ALL
    SELECT 'QUI1101', 'Química General y Estequiometría', 'Estructura atómica, enlaces químicos, soluciones y equilibrios reactivos' FROM dual UNION ALL
    SELECT 'MET1101', 'Metodología de la Investigación Científica', 'Fundamentos epistémicos, diseño experimental y redacción de proyectos' FROM dual UNION ALL
    -- Informática, Software y Datos (11-25)
    SELECT 'INF1101', 'Fundamentos de Programación Algorítmica', 'Lógica secuencial, estructuras de control y desarrollo procedural estructurado' FROM dual UNION ALL
    SELECT 'INF1201', 'Programación Orientada a Objetos', 'Clases, polimorfismo, herencia y patrones de diseño aplicados' FROM dual UNION ALL
    SELECT 'INF2101', 'Estructuras de Datos Avanzadas', 'Árboles binarios, grafos, tablas hash y complejidad algorítmica' FROM dual UNION ALL
    SELECT 'INF2201', 'Taller de Base de Datos', 'Modelamiento relacional, normalización y programación SQL/PL-SQL corporativo' FROM dual UNION ALL
    SELECT 'INF2301', 'Administración y Seguridad en Bases de Datos', 'Gestión de tablespaces, respaldos, afinamiento y seguridad de datos' FROM dual UNION ALL
    SELECT 'INF3101', 'Ingeniería de Software y Calidad', 'Ciclos de vida, metodologías ágiles Scrum, pruebas unitarias e integración' FROM dual UNION ALL
    SELECT 'INF3201', 'Arquitectura de Software y Microservicios', 'Diseño distribuido, APIs RESTful, contenedores Docker y orquestación' FROM dual UNION ALL
    SELECT 'INF3301', 'Desarrollo de Aplicaciones Web Fullstack', 'Construcción frontend y backend reactivo con arquitecturas cliente-servidor' FROM dual UNION ALL
    SELECT 'INF3401', 'Desarrollo de Aplicaciones Móviles', 'Creación de software para dispositivos móviles nativos y multiplataforma' FROM dual UNION ALL
    SELECT 'INF4101', 'Sistemas Operativos y Concurrencia', 'Gestión de procesos, memoria virtual, concurrencia y llamadas al sistema' FROM dual UNION ALL
    SELECT 'INF4201', 'Redes de Comunicación y Protocolos', 'Modelo OSI/TCP-IP, enrutamiento estático/dinámico y conmutación de paquetes' FROM dual UNION ALL
    SELECT 'INF4301', 'Seguridad de la Información y Ciberseguridad', 'Criptografía, análisis de vulnerabilidades, ethical hacking y normativas ISO' FROM dual UNION ALL
    SELECT 'INF4401', 'Inteligencia Artificial y Machine Learning', 'Modelos supervisados, redes neuronales y procesamiento del lenguaje natural' FROM dual UNION ALL
    SELECT 'INF4501', 'Minería de Datos y Big Data Analytics', 'Extracción y procesamiento masivo con arquitecturas Hadoop y Spark' FROM dual UNION ALL
    SELECT 'INF4601', 'Gestión Estratégica de Proyectos TI', 'Formulación y dirección basada en estándares PMI y gobernanza COBIT/ITIL' FROM dual UNION ALL
    -- Eléctrica y Automatización (26-33)
    SELECT 'ELE1101', 'Circuitos Eléctricos y Redes', 'Análisis de redes en corriente continua y alterna, teoremas fundamentales' FROM dual UNION ALL
    SELECT 'ELE1201', 'Electrónica Análoga y Semiconductores', 'Diodos, transistores BJT/MOSFET y diseño de amplificadores operacionales' FROM dual UNION ALL
    SELECT 'ELE2101', 'Sistemas Digitales y Microcontroladores', 'Lógica combinacional y secuencial, programación de microcontroladores' FROM dual UNION ALL
    SELECT 'ELE2201', 'Máquinas Eléctricas y Transformadores', 'Motores de inducción, generadores síncronos y transformadores de potencia' FROM dual UNION ALL
    SELECT 'ELE3101', 'Sistemas Eléctricos de Potencia', 'Flujo de potencia, estabilidad de red, cortocircuitos y despacho económico' FROM dual UNION ALL
    SELECT 'ELE3201', 'Sistemas de Control Automático', 'Lazos de retroalimentación, diagramas de Bode, controladores PID y estabilidad' FROM dual UNION ALL
    SELECT 'ELE3301', 'Automatización y Controladores PLC', 'Programación en lenguaje Ladder, automatismos industriales y sistemas SCADA' FROM dual UNION ALL
    SELECT 'ELE4101', 'Energías Renovables y Redes Inteligentes', 'Sistemas fotovoltaicos, generación eólica e integración Smart Grid' FROM dual UNION ALL
    -- Mecánica e Industrial (34-42)
    SELECT 'MEC1101', 'Estática y Dinámica de Cuerpos Rígidos', 'Equilibrio de partículas, fuerzas internas, momentos de inercia y cinemática' FROM dual UNION ALL
    SELECT 'MEC1201', 'Resistencia de Materiales Estructurales', 'Esfuerzo, deformación axial, torsión, flexión y criterios de falla mecánica' FROM dual UNION ALL
    SELECT 'MEC2101', 'Mecánica de Fluidos e Hidráulica', 'Cinemática de fluidos, ecuación de Bernoulli, bombas y pérdidas en tuberías' FROM dual UNION ALL
    SELECT 'MEC2201', 'Transferencia de Calor y Masa', 'Conducción, convección, radiación y diseño de intercambiadores de calor' FROM dual UNION ALL
    SELECT 'MEC3101', 'Elementos de Máquinas y Diseño CAD', 'Engranajes, rodamientos, ejes de transmisión y modelado paramétrico 3D' FROM dual UNION ALL
    SELECT 'IND2101', 'Investigación de Operaciones y Optimización', 'Programación lineal, método simplex, teoría de colas y programación entera' FROM dual UNION ALL
    SELECT 'IND3101', 'Gestión de Operaciones y Logística', 'Planificación de la demanda, control de inventarios MRP y cadena de suministro' FROM dual UNION ALL
    SELECT 'IND3201', 'Ingeniería de Calidad y Lean Manufacturing', 'Metodología Seis Sigma, control estadístico y eliminación de desperdicios' FROM dual UNION ALL
    SELECT 'IND4101', 'Evaluación Social y Privada de Proyectos', 'Flujo de caja libre, VAN, TIR, análisis de sensibilidad y riesgo financiero' FROM dual UNION ALL
    -- Economía, Negocios y Finanzas (43-52)
    SELECT 'ECO1101', 'Microeconomía del Mercado', 'Teoría del consumidor, función de producción, monopolios y mercados competitivos' FROM dual UNION ALL
    SELECT 'ECO1201', 'Macroeconomía y Políticas Públicas', 'Crecimiento económico, inflación, desempleo, política monetaria y fiscal' FROM dual UNION ALL
    SELECT 'ECO2101', 'Econometría Aplicada a Negocios', 'Regresión lineal múltiple, heterocedasticidad, series de tiempo y pronósticos' FROM dual UNION ALL
    SELECT 'ADM1101', 'Fundamentos de Administración de Empresas', 'Planificación estratégica, estructura organizacional, liderazgo y control' FROM dual UNION ALL
    SELECT 'MKT2101', 'Marketing Estratégico y Comportamiento del Consumidor', 'Segmentación de mercado, posicionamiento de marca y marketing mix digital' FROM dual UNION ALL
    SELECT 'FIN2101', 'Matemáticas Financieras y Evaluación de Inversiones', 'Interés simple/compuesto, amortizaciones, bonos y valor del dinero en el tiempo' FROM dual UNION ALL
    SELECT 'FIN3101', 'Finanzas Corporativas y Mercado de Capitales', 'Estructura de capital, costo promedio ponderado WACC y valorización de empresas' FROM dual UNION ALL
    SELECT 'NEG3101', 'Dirección Estratégica y Toma de Decisiones', 'Ventaja competitiva, análisis FODA/Porter y matrices de decisión ejecutiva' FROM dual UNION ALL
    SELECT 'NEG4101', 'Gestión de Personas y Liderazgo Organizacional', 'Atracción de talento, evaluación del desempeño y clima laboral colaborativo' FROM dual UNION ALL
    SELECT 'NEG4201', 'Negociación y Resolución de Conflictos', 'Estrategias de negociación integrativa Harvard y manejo de acuerdos comerciales' FROM dual UNION ALL
    -- Contabilidad y Auditoría (53-60)
    SELECT 'CON1101', 'Contabilidad Financiera I', 'Partida doble, balance general, estado de resultados y principios IFRS/NIIF' FROM dual UNION ALL
    SELECT 'CON1201', 'Contabilidad Financiera II', 'Activos fijos, pasivos de largo plazo, patrimonio y flujos de efectivo' FROM dual UNION ALL
    SELECT 'CON2101', 'Contabilidad de Costos y Presupuestos', 'Costeo por absorción, costeo directo ABC y formulación presupuestaria maestra' FROM dual UNION ALL
    SELECT 'CON3101', 'Auditoría de Estados Financieros', 'Normas internacionales de auditoría NIA, control interno y dictámenes' FROM dual UNION ALL
    SELECT 'CON3201', 'Auditoría Forense y Detección de Fraudes', 'Técnicas de investigación de ilícitos financieros y lavado de activos' FROM dual UNION ALL
    SELECT 'CON4101', 'Tributaria I: Impuesto a la Renta', 'Determinación de base imponible, régimen general e impuestos finales' FROM dual UNION ALL
    SELECT 'CON4201', 'Tributaria II: Impuestos Indirectos y Aduaneros', 'Tratamiento del IVA, franquicias tributarias y aranceles de comercio exterior' FROM dual UNION ALL
    SELECT 'CON4301', 'Planificación y Gestión Tributaria Empresarial', 'Optimización tributaria legítima y cumplimiento fiscal corporativo' FROM dual UNION ALL
    -- Ciencias Jurídicas y Derecho (61-70)
    SELECT 'DER1101', 'Introducción a la Teoría del Derecho', 'Normas jurídicas, fuentes del derecho, validez y ordenamiento constitucional' FROM dual UNION ALL
    SELECT 'DER1201', 'Derecho Constitucional e Instituciones', 'Bases de la institucionalidad, derechos fundamentales y recursos de protección' FROM dual UNION ALL
    SELECT 'DER2101', 'Derecho Civil: Acto Jurídico y Personas', 'Teoría del negocio jurídico, capacidad, vicios del consentimiento e invalidez' FROM dual UNION ALL
    SELECT 'DER2201', 'Derecho Civil: Bienes y Derechos Reales', 'Dominio, posesión, modos de adquirir, servidumbres e hipotecas' FROM dual UNION ALL
    SELECT 'DER3101', 'Derecho Civil: Obligaciones y Contratos', 'Clasificación de obligaciones, responsabilidad contractual y contratos típicos' FROM dual UNION ALL
    SELECT 'DER3201', 'Derecho Penal: Parte General y Teoría del Delito', 'Tipicidad, antijuridicidad, culpabilidad, penas y medidas de seguridad' FROM dual UNION ALL
    SELECT 'DER3301', 'Derecho Penal: Delitos Especiales y Económicos', 'Delitos patrimoniales, contra las personas, corrupción y libre competencia' FROM dual UNION ALL
    SELECT 'DER4101', 'Derecho Procesal Orgánico y Civil', 'Jurisdicción, competencia, reglas del juicio ordinario civil y recursos procesales' FROM dual UNION ALL
    SELECT 'DER4201', 'Derecho del Trabajo y Seguridad Social', 'Contrato individual, negociación colectiva, sindicatos y previsión social' FROM dual UNION ALL
    SELECT 'DER4301', 'Derecho Comercial y Sociedades', 'Actos de comercio, sociedades de capital, títulos de crédito y reorganización concursal' FROM dual UNION ALL
    -- Medicina, Salud y Enfermería (71-85)
    SELECT 'MED1101', 'Anatomía Humana Topográfica', 'Estudio descriptivo del sistema musculoesquelético, órganos y cavidades' FROM dual UNION ALL
    SELECT 'MED1201', 'Histología y Biología Celular Médica', 'Estructura microscópica de tejidos fundamentales y ultraestructura celular' FROM dual UNION ALL
    SELECT 'MED2101', 'Fisiología Humana de Sistemas', 'Fisiología cardiovascular, respiratoria, renal, digestiva y endocrina' FROM dual UNION ALL
    SELECT 'MED2201', 'Bioquímica Clínica y Metabolismo', 'Rutas metabólicas, bioenergética, enzimas y alteraciones moleculares' FROM dual UNION ALL
    SELECT 'MED3101', 'Microbiología Médica e Inmunología', 'Bacteriología, virología, respuesta inmune innata/adaptativa y vacunas' FROM dual UNION ALL
    SELECT 'MED3201', 'Farmacología General y Terapéutica', 'Farmacocinética, farmacodinamia, toxicología y uso racional de fármacos' FROM dual UNION ALL
    SELECT 'MED3301', 'Fisiopatología Médica Integrada', 'Mecanismos de producción de enfermedades en los grandes sistemas orgánicos' FROM dual UNION ALL
    SELECT 'MED4101', 'Semiología Clínica y Diagnóstico', 'Técnicas de anamnesis, examen físico segmentario y razonamiento clínico' FROM dual UNION ALL
    SELECT 'MED4201', 'Medicina Interna y Diagnóstico Diferencial', 'Patologías prevalentes del adulto, tratamiento y derivación oportuna' FROM dual UNION ALL
    SELECT 'MED4301', 'Cirugía General y Pabellón', 'Fundamentos quirúrgicos, asepsia, cicatrización y urgencias traumáticas' FROM dual UNION ALL
    SELECT 'MED4401', 'Salud Pública y Epidemiología', 'Determinantes sociales, bioestadística aplicada y vigilancia epidemiológica' FROM dual UNION ALL
    SELECT 'ENF1101', 'Fundamentos y Modelos de Enfermería', 'Proceso de atención de enfermería PAE, ética del cuidado y rol profesional' FROM dual UNION ALL
    SELECT 'ENF2101', 'Enfermería en Salud Familiar y Comunitaria', 'Atención primaria de salud APS, control del niño sano y programas de inmunización' FROM dual UNION ALL
    SELECT 'ENF3101', 'Cuidados de Enfermería en el Adulto Mayor', 'Geriatría aplicada, fragilidad, polifarmacia y cuidados paliativos' FROM dual UNION ALL
    SELECT 'ENF4101', 'Gestión de Servicios de Enfermería y Calidad Hospitalaria', 'Liderazgo en unidades clínicas, acreditación y seguridad del paciente' FROM dual UNION ALL
    -- Psicología y Ciencias del Comportamiento (86-93)
    SELECT 'PSI1101', 'Historia y Fundamentos de la Psicología', 'Evolución de las corrientes psicológicas, conductismo, psicoanálisis y cognitivismo' FROM dual UNION ALL
    SELECT 'PSI1201', 'Procesos Psicológicos Básicos', 'Percepción, memoria, atención, aprendizaje, motivación y procesos emocionales' FROM dual UNION ALL
    SELECT 'PSI2101', 'Psicología del Desarrollo: Infancia y Adolescencia', 'Hitos madurativos, desarrollo cognitivo de Piaget y teoría del apego de Bowlby' FROM dual UNION ALL
    SELECT 'PSI2201', 'Psicología del Desarrollo: Adulto y Envejecimiento', 'Transiciones psicosociales, envejecimiento activo y duelo' FROM dual UNION ALL
    SELECT 'PSI3101', 'Psicopatología y Diagnóstico Clínico', 'Criterios diagnósticos DSM-5 y CIE-11 para trastornos de la conducta y humor' FROM dual UNION ALL
    SELECT 'PSI3201', 'Evaluación Psicológica y Psicometría', 'Construcción y aplicación de tests psicométricos y pruebas proyectivas' FROM dual UNION ALL
    SELECT 'PSI4101', 'Técnicas de Intervención Psicoterapéutica', 'Modelos cognitivo-conductuales, sistémicos y humanistas aplicados' FROM dual UNION ALL
    SELECT 'PSI4201', 'Psicología Organizacional y del Trabajo', 'Selección de personal por competencias, clima y evaluación 360 grados' FROM dual UNION ALL
    -- Arquitectura y Urbanismo (94-101)
    SELECT 'ARQ1101', 'Taller de Arquitectura I: Espacio y Forma', 'Exploración volumétrica, escala, luz y relaciones espaciales básicas' FROM dual UNION ALL
    SELECT 'ARQ1201', 'Taller de Arquitectura II: Habitabilidad', 'Diseño de vivienda unifamiliar y comprensión del entorno habitable' FROM dual UNION ALL
    SELECT 'ARQ2101', 'Geometría Descriptiva y Proyecciones', 'Sistemas de representación diédrica, sombras y perspectivas axonométricas' FROM dual UNION ALL
    SELECT 'ARQ2201', 'Modelamiento BIM y Tecnologías Constructivas', 'Diseño coordinado en Autodesk Revit y gestión de modelos paramétricos' FROM dual UNION ALL
    SELECT 'ARQ3101', 'Sistemas Constructivos y Materiales', 'Hormigón armado, estructuras de acero, madera laminada y envolventes' FROM dual UNION ALL
    SELECT 'ARQ3201', 'Historia de la Arquitectura y el Hábitat', 'Análisis crítico desde la antigüedad hasta el movimiento moderno contemporáneo' FROM dual UNION ALL
    SELECT 'ARQ4101', 'Urbanismo y Planificación Territorial', 'Morfología urbana, planes reguladores comunales y movilidad sostenible' FROM dual UNION ALL
    SELECT 'ARQ4201', 'Arquitectura Bioclimática y Eficiencia Energética', 'Asoleamiento, ventilación pasiva, confort térmico y certificación sustentable' FROM dual UNION ALL
    -- Diseño Gráfico Digital (102-107)
    SELECT 'DSG1101', 'Fundamentos del Diseño y Teoría del Color', 'Leyes de la Gestalt, armonía cromática, balance compositivo y semiótica visual' FROM dual UNION ALL
    SELECT 'DSG1201', 'Tipografía y Composición Editorial', 'Jerarquía tipográfica, anatomía de la letra, grillas y diagramación editorial' FROM dual UNION ALL
    SELECT 'DSG2101', 'Ilustración Digital y Arte Vectorial', 'Técnicas de ilustración con Adobe Illustrator y generación de activos vectoriales' FROM dual UNION ALL
    SELECT 'DSG2201', 'Diseño de Identidad Visual y Branding', 'Construcción de manuales de marca, imagotipos y posicionamiento visual' FROM dual UNION ALL
    SELECT 'DSG3101', 'Diseño de Experiencia e Interfaz UX/UI', 'Wireframing, prototipado interactivo en Figma y pruebas de usabilidad' FROM dual UNION ALL
    SELECT 'DSG3201', 'Animación y Motion Graphics Digital', 'Composición de gráficos animados 2D y postproducción en After Effects' FROM dual UNION ALL
    -- Kinesiología y Odontología (108-115)
    SELECT 'KIN1101', 'Biomecánica del Movimiento Humano', 'Cinemática articular, torque muscular, electromiografía y análisis de marcha' FROM dual UNION ALL
    SELECT 'KIN2101', 'Kinesioterapia Musculoesquelética', 'Terapia manual ortopédica, ejercicio terapéutico y rehabilitación funcional' FROM dual UNION ALL
    SELECT 'KIN3101', 'Rehabilitación Cardiorrespiratoria', 'Fisioterapia ventilatoria, reentrenamiento al esfuerzo y espirometría' FROM dual UNION ALL
    SELECT 'KIN4101', 'Neurokinesiología y Control Motor', 'Rehabilitación del daño cerebral adquirido, ACV y facilitación neuromuscular' FROM dual UNION ALL
    SELECT 'ODO1101', 'Anatomía Dentaria y Oclusión', 'Morfología de dientes temporales/permanentes y dinámica articular temporomandibular' FROM dual UNION ALL
    SELECT 'ODO2101', 'Biomateriales Dentales y Restauración', 'Resinas compuestas, cerámicas dentales, ionómeros de vidrio y adhesión' FROM dual UNION ALL
    SELECT 'ODO3101', 'Cariología y Odontología Restauradora', 'Diagnóstico temprano de caries, preparaciones cavitarias y sellantes' FROM dual UNION ALL
    SELECT 'ODO4101', 'Periodoncia y Cirugía Bucal Básica', 'Enfermedades gingivoperiodontales, raspado radicular y exodoncias simples' FROM dual UNION ALL
    -- Medicina Veterinaria (116-120)
    SELECT 'VET1101', 'Anatomía y Fisiología Veterinaria Comparada', 'Estructuras comparadas entre rumiantes, equinos, caninos y felinos' FROM dual UNION ALL
    SELECT 'VET2101', 'Farmacología y Terapéutica Veterinaria', 'Dosificación, anestesiología animal y quimioterapéuticos veterinarios' FROM dual UNION ALL
    SELECT 'VET3101', 'Medicina Interna de Animales Menores', 'Enfermedades infecciosas, digestivas y metabólicas en caninos y felinos' FROM dual UNION ALL
    SELECT 'VET3201', 'Medicina y Producción en Animales Mayores', 'Sanidad de rodeos lecheros, rumiantes, equinos y programas de nutrición' FROM dual UNION ALL
    SELECT 'VET4101', 'Epidemiología Veterinaria y Zoonosis', 'Control de rabia, brucelosis, tuberculosis e inocuidad alimentaria' FROM dual
);

-- 2.3 SALAS (12 REGISTROS)
INSERT INTO sala (sigla_sala, capacidad)
SELECT 
    CASE LEVEL
        WHEN 1 THEN 'A-101' WHEN 2 THEN 'A-102' WHEN 3 THEN 'A-201' WHEN 4 THEN 'A-202'
        WHEN 5 THEN 'B-101' WHEN 6 THEN 'B-102' WHEN 7 THEN 'B-201' WHEN 8 THEN 'C-101'
        WHEN 9 THEN 'C-201' WHEN 10 THEN 'D-101' WHEN 11 THEN 'D-102' WHEN 12 THEN 'AUD-01'
    END AS sigla,
    CASE LEVEL
        WHEN 1 THEN 40 WHEN 2 THEN 35 WHEN 3 THEN 50 WHEN 4 THEN 45
        WHEN 5 THEN 30 WHEN 6 THEN 25 WHEN 7 THEN 60 WHEN 8 THEN 70
        WHEN 9 THEN 80 WHEN 10 THEN 45 WHEN 11 THEN 30 WHEN 12 THEN 120
    END AS cap
FROM dual
CONNECT BY LEVEL <= 12;

-- 2.4 PROFESORES (60 REGISTROS CON RUN VÁLIDO, NOMBRES RICOS Y FECHA DE NACIMIENTO)
INSERT INTO profesor (run_profesor, dv_profesor, nombres, apellido_paterno, apellido_materno, fecha_nacimiento)
WITH generador_run AS (
    SELECT (11000000 + (LEVEL * 13579)) AS run, LEVEL AS idx
    FROM dual
    CONNECT BY LEVEL <= 60
),
nombres_1 AS (
    SELECT LEVEL AS id, CASE LEVEL
        WHEN 1 THEN 'Juan' WHEN 2 THEN 'Carlos' WHEN 3 THEN 'Roberto' WHEN 4 THEN 'Luis'
        WHEN 5 THEN 'Fernando' WHEN 6 THEN 'Jorge' WHEN 7 THEN 'Mauricio' WHEN 8 THEN 'Gonzalo'
        WHEN 9 THEN 'Rodrigo' WHEN 10 THEN 'Patricio' WHEN 11 THEN 'María' WHEN 12 THEN 'Ana'
        WHEN 13 THEN 'Claudia' WHEN 14 THEN 'Patricia' WHEN 15 THEN 'Daniela' WHEN 16 THEN 'Andrea'
        WHEN 17 THEN 'Camila' WHEN 18 THEN 'Verónica' WHEN 19 THEN 'Loreto' WHEN 20 THEN 'Marcela'
    END AS val FROM dual CONNECT BY LEVEL <= 20
),
nombres_2 AS (
    SELECT LEVEL AS id, CASE LEVEL
        WHEN 1 THEN 'Alberto' WHEN 2 THEN 'Ignacio' WHEN 3 THEN 'Esteban' WHEN 4 THEN 'Andrés'
        WHEN 5 THEN 'Eduardo' WHEN 6 THEN 'Alejandro' WHEN 7 THEN 'Javier' WHEN 8 THEN 'Felipe'
        WHEN 9 THEN 'Isabel' WHEN 10 THEN 'Soledad' WHEN 11 THEN 'Fernanda' WHEN 12 THEN 'Beatriz'
        WHEN 13 THEN 'Gabriela' WHEN 14 THEN 'Carolina' WHEN 15 THEN 'Elena' WHEN 16 THEN 'Cristina'
        WHEN 17 THEN 'Teresa' WHEN 18 THEN 'Paz' WHEN 19 THEN 'Alicia' WHEN 20 THEN 'Lucía'
    END AS val FROM dual CONNECT BY LEVEL <= 20
),
apellidos_p AS (
    SELECT LEVEL AS id, CASE LEVEL
        WHEN 1 THEN 'González' WHEN 2 THEN 'Rodríguez' WHEN 3 THEN 'Pérez' WHEN 4 THEN 'Martínez'
        WHEN 5 THEN 'Gómez' WHEN 6 THEN 'Silva' WHEN 7 THEN 'Rojas' WHEN 8 THEN 'Díaz'
        WHEN 9 THEN 'Torres' WHEN 10 THEN 'Morales' WHEN 11 THEN 'López' WHEN 12 THEN 'Castro'
        WHEN 13 THEN 'Vargas' WHEN 14 THEN 'Ramírez' WHEN 15 THEN 'Herrera' WHEN 16 THEN 'Muñoz'
        WHEN 17 THEN 'Carrasco' WHEN 18 THEN 'Sanhueza' WHEN 19 THEN 'Espinoza' WHEN 20 THEN 'Valenzuela'
        WHEN 21 THEN 'Contreras' WHEN 22 THEN 'Sepúlveda' WHEN 23 THEN 'Fuentes' WHEN 24 THEN 'Vergara'
        WHEN 25 THEN 'Santander' WHEN 26 THEN 'Navarrete' WHEN 27 THEN 'Araya' WHEN 28 THEN 'Bravo'
        WHEN 29 THEN 'Ríos' WHEN 30 THEN 'Garrido'
    END AS val FROM dual CONNECT BY LEVEL <= 30
),
apellidos_m AS (
    SELECT LEVEL AS id, CASE LEVEL
        WHEN 1 THEN 'Figueroa' WHEN 2 THEN 'Bustamante' WHEN 3 THEN 'Poblete' WHEN 4 THEN 'Salinas'
        WHEN 5 THEN 'Maldonado' WHEN 6 THEN 'Gallardo' WHEN 7 THEN 'Pizarro' WHEN 8 THEN 'Guzmán'
        WHEN 9 THEN 'Alarcón' WHEN 10 THEN 'Vidal' WHEN 11 THEN 'Cárdenas' WHEN 12 THEN 'Paredes'
        WHEN 13 THEN 'Miranda' WHEN 14 THEN 'Oyarzún' WHEN 15 THEN 'Pacheco' WHEN 16 THEN 'Cornejo'
        WHEN 17 THEN 'Godoy' WHEN 18 THEN 'Leiva' WHEN 19 THEN 'Venegas' WHEN 20 THEN 'Medina'
        WHEN 21 THEN 'Toledo' WHEN 22 THEN 'Valdés' WHEN 23 THEN 'Saavedra' WHEN 24 THEN 'Sandoval'
        WHEN 25 THEN 'Aguilera' WHEN 26 THEN 'Barrientos' WHEN 27 THEN 'Manríquez' WHEN 28 THEN 'Lagos'
        WHEN 29 THEN 'Donoso' WHEN 30 THEN 'Peña'
    END AS val FROM dual CONNECT BY LEVEL <= 30
),
rut_base AS (
    SELECT 
        g.run,
        g.idx,
        SUBSTR(LPAD(TO_CHAR(g.run), 8, '0'), 1, 1) AS d1,
        SUBSTR(LPAD(TO_CHAR(g.run), 8, '0'), 2, 1) AS d2,
        SUBSTR(LPAD(TO_CHAR(g.run), 8, '0'), 3, 1) AS d3,
        SUBSTR(LPAD(TO_CHAR(g.run), 8, '0'), 4, 1) AS d4,
        SUBSTR(LPAD(TO_CHAR(g.run), 8, '0'), 5, 1) AS d5,
        SUBSTR(LPAD(TO_CHAR(g.run), 8, '0'), 6, 1) AS d6,
        SUBSTR(LPAD(TO_CHAR(g.run), 8, '0'), 7, 1) AS d7,
        SUBSTR(LPAD(TO_CHAR(g.run), 8, '0'), 8, 1) AS d8
    FROM generador_run g
),
profesores_calculados AS (
    SELECT 
        rb.run,
        CASE 
            WHEN (11 - MOD((TO_NUMBER(d8)*2 + TO_NUMBER(d7)*3 + TO_NUMBER(d6)*4 + TO_NUMBER(d5)*5 + TO_NUMBER(d4)*6 + TO_NUMBER(d3)*7 + TO_NUMBER(d2)*2 + TO_NUMBER(d1)*3), 11)) = 10 THEN 'K'
            WHEN (11 - MOD((TO_NUMBER(d8)*2 + TO_NUMBER(d7)*3 + TO_NUMBER(d6)*4 + TO_NUMBER(d5)*5 + TO_NUMBER(d4)*6 + TO_NUMBER(d3)*7 + TO_NUMBER(d2)*2 + TO_NUMBER(d1)*3), 11)) = 11 THEN '0'
            ELSE TO_CHAR(11 - MOD((TO_NUMBER(d8)*2 + TO_NUMBER(d7)*3 + TO_NUMBER(d6)*4 + TO_NUMBER(d5)*5 + TO_NUMBER(d4)*6 + TO_NUMBER(d3)*7 + TO_NUMBER(d2)*2 + TO_NUMBER(d1)*3), 11))
        END AS dv,
        n1.val || ' ' || n2.val AS nombres,
        ap.val AS apellido_paterno,
        am.val AS apellido_materno,
        TO_DATE('1965-03-15', 'YYYY-MM-DD') + (MOD(rb.idx * 157, 9500)) AS fecha_nacimiento
    FROM rut_base rb
    JOIN nombres_1 n1 ON n1.id = (MOD(rb.idx * 3, 20) + 1)
    JOIN nombres_2 n2 ON n2.id = (MOD(rb.idx * 7, 20) + 1)
    JOIN apellidos_p ap ON ap.id = (MOD(rb.idx * 11, 30) + 1)
    JOIN apellidos_m am ON am.id = (MOD(rb.idx * 17, 30) + 1)
)
SELECT run, dv, nombres, apellido_paterno, apellido_materno, fecha_nacimiento
FROM profesores_calculados;

-- 2.5 ESTUDIANTES (1,000 REGISTROS CON RUN VÁLIDO, NOMBRES VARIADOS Y FECHA DE NACIMIENTO)
INSERT INTO estudiante (run_estudiante, dv_estudiante, nombres, apellido_paterno, apellido_materno, fecha_nacimiento, id_carrera)
WITH generador_run_est AS (
    SELECT (20000000 + (LEVEL * 7391)) AS run, LEVEL AS idx
    FROM dual
    CONNECT BY LEVEL <= 1000
),
nombres_1 AS (
    SELECT LEVEL AS id, CASE LEVEL
        WHEN 1 THEN 'Carlos' WHEN 2 THEN 'Laura' WHEN 3 THEN 'Pedro' WHEN 4 THEN 'María'
        WHEN 5 THEN 'Javier' WHEN 6 THEN 'Valentina' WHEN 7 THEN 'Diego' WHEN 8 THEN 'Catalina'
        WHEN 9 THEN 'Andrés' WHEN 10 THEN 'Camila' WHEN 11 THEN 'Francisco' WHEN 12 THEN 'Daniela'
        WHEN 13 THEN 'Cristian' WHEN 14 THEN 'Valeria' WHEN 15 THEN 'Nicolás' WHEN 16 THEN 'Francisca'
        WHEN 17 THEN 'Vicente' WHEN 18 THEN 'Constanza' WHEN 19 THEN 'Matías' WHEN 20 THEN 'Isidora'
        WHEN 21 THEN 'Sebastián' WHEN 22 THEN 'Sofía' WHEN 23 THEN 'Tomás' WHEN 24 THEN 'Antonia'
        WHEN 25 THEN 'Joaquín' WHEN 26 THEN 'Martina' WHEN 27 THEN 'Felipe' WHEN 28 THEN 'Fernanda'
        WHEN 29 THEN 'Benjamín' WHEN 30 THEN 'Trinidad'
    END AS val FROM dual CONNECT BY LEVEL <= 30
),
nombres_2 AS (
    SELECT LEVEL AS id, CASE LEVEL
        WHEN 1 THEN 'José' WHEN 2 THEN 'Cristina' WHEN 3 THEN 'Antonio' WHEN 4 THEN 'Fernanda'
        WHEN 5 THEN 'Enrique' WHEN 6 THEN 'Andrea' WHEN 7 THEN 'Alejandro' WHEN 8 THEN 'Paz'
        WHEN 9 THEN 'Eduardo' WHEN 10 THEN 'Ignacia' WHEN 11 THEN 'Manuel' WHEN 12 THEN 'Alejandra'
        WHEN 13 THEN 'Mauricio' WHEN 14 THEN 'Belén' WHEN 15 THEN 'Andrés' WHEN 16 THEN 'Isabel'
        WHEN 17 THEN 'Ignacio' WHEN 18 THEN 'Javiera' WHEN 19 THEN 'Esteban' WHEN 20 THEN 'Valentina'
        WHEN 21 THEN 'Alonso' WHEN 22 THEN 'Lucía' WHEN 23 THEN 'Patricio' WHEN 24 THEN 'Emilia'
        WHEN 25 THEN 'Gabriel' WHEN 26 THEN 'Victoria' WHEN 27 THEN 'Rodrigo' WHEN 28 THEN 'Julieta'
        WHEN 29 THEN 'Maximiliano' WHEN 30 THEN 'Renata'
    END AS val FROM dual CONNECT BY LEVEL <= 30
),
apellidos_p AS (
    SELECT LEVEL AS id, CASE LEVEL
        WHEN 1 THEN 'Fernández' WHEN 2 THEN 'Castro' WHEN 3 THEN 'López' WHEN 4 THEN 'Gómez'
        WHEN 5 THEN 'Pérez' WHEN 6 THEN 'Muñoz' WHEN 7 THEN 'Rojas' WHEN 8 THEN 'Olivares'
        WHEN 9 THEN 'Sanhueza' WHEN 10 THEN 'Toro' WHEN 11 THEN 'Álvarez' WHEN 12 THEN 'García'
        WHEN 13 THEN 'Palma' WHEN 14 THEN 'Carrasco' WHEN 15 THEN 'Díaz' WHEN 16 THEN 'Cáceres'
        WHEN 17 THEN 'Molina' WHEN 18 THEN 'Hernández' WHEN 19 THEN 'Martínez' WHEN 20 THEN 'González'
        WHEN 21 THEN 'Espinoza' WHEN 22 THEN 'Ramos' WHEN 23 THEN 'Ramírez' WHEN 24 THEN 'Valenzuela'
        WHEN 25 THEN 'Soto' WHEN 26 THEN 'Abarca' WHEN 27 THEN 'Bravo' WHEN 28 THEN 'Bustos'
        WHEN 29 THEN 'Campos' WHEN 30 THEN 'Castillo' WHEN 31 THEN 'Cisternas' WHEN 32 THEN 'Cordero'
        WHEN 33 THEN 'Cornejo' WHEN 34 THEN 'Duran' WHEN 35 THEN 'Escobar' WHEN 36 THEN 'Farías'
        WHEN 37 THEN 'Fuenzalida' WHEN 38 THEN 'Gajardo' WHEN 39 THEN 'Godoy' WHEN 40 THEN 'Guerrero'
    END AS val FROM dual CONNECT BY LEVEL <= 40
),
apellidos_m AS (
    SELECT LEVEL AS id, CASE LEVEL
        WHEN 1 THEN 'Henríquez' WHEN 2 THEN 'Hidalgo' WHEN 3 THEN 'Ibáñez' WHEN 4 THEN 'Jara'
        WHEN 5 THEN 'Lagos' WHEN 6 THEN 'Lara' WHEN 7 THEN 'Leal' WHEN 8 THEN 'Maldonado'
        WHEN 9 THEN 'Manríquez' WHEN 10 THEN 'Maturana' WHEN 11 THEN 'Medina' WHEN 12 THEN 'Mena'
        WHEN 13 THEN 'Méndez' WHEN 14 THEN 'Miranda' WHEN 15 THEN 'Monroy' WHEN 16 THEN 'Montes'
        WHEN 17 THEN 'Mora' WHEN 18 THEN 'Morales' WHEN 19 THEN 'Navarrete' WHEN 20 THEN 'Navarro'
        WHEN 21 THEN 'Núñez' WHEN 22 THEN 'Ojeda' WHEN 23 THEN 'Olguín' WHEN 24 THEN 'Ortega'
        WHEN 25 THEN 'Ortiz' WHEN 26 THEN 'Osorio' WHEN 27 THEN 'Pacheco' WHEN 28 THEN 'Padilla'
        WHEN 29 THEN 'Parra' WHEN 30 THEN 'Peña' WHEN 31 THEN 'Pino' WHEN 32 THEN 'Pizarro'
        WHEN 33 THEN 'Poblete' WHEN 34 THEN 'Ponce' WHEN 35 THEN 'Quezada' WHEN 36 THEN 'Quintana'
        WHEN 37 THEN 'Reyes' WHEN 38 THEN 'Ríos' WHEN 39 THEN 'Rivas' WHEN 40 THEN 'Rivera'
    END AS val FROM dual CONNECT BY LEVEL <= 40
),
rut_base_est AS (
    SELECT 
        g.run,
        g.idx,
        SUBSTR(LPAD(TO_CHAR(g.run), 8, '0'), 1, 1) AS d1,
        SUBSTR(LPAD(TO_CHAR(g.run), 8, '0'), 2, 1) AS d2,
        SUBSTR(LPAD(TO_CHAR(g.run), 8, '0'), 3, 1) AS d3,
        SUBSTR(LPAD(TO_CHAR(g.run), 8, '0'), 4, 1) AS d4,
        SUBSTR(LPAD(TO_CHAR(g.run), 8, '0'), 5, 1) AS d5,
        SUBSTR(LPAD(TO_CHAR(g.run), 8, '0'), 6, 1) AS d6,
        SUBSTR(LPAD(TO_CHAR(g.run), 8, '0'), 7, 1) AS d7,
        SUBSTR(LPAD(TO_CHAR(g.run), 8, '0'), 8, 1) AS d8
    FROM generador_run_est g
),
estudiantes_calculados AS (
    SELECT 
        rbe.run,
        CASE 
            WHEN (11 - MOD((TO_NUMBER(d8)*2 + TO_NUMBER(d7)*3 + TO_NUMBER(d6)*4 + TO_NUMBER(d5)*5 + TO_NUMBER(d4)*6 + TO_NUMBER(d3)*7 + TO_NUMBER(d2)*2 + TO_NUMBER(d1)*3), 11)) = 10 THEN 'K'
            WHEN (11 - MOD((TO_NUMBER(d8)*2 + TO_NUMBER(d7)*3 + TO_NUMBER(d6)*4 + TO_NUMBER(d5)*5 + TO_NUMBER(d4)*6 + TO_NUMBER(d3)*7 + TO_NUMBER(d2)*2 + TO_NUMBER(d1)*3), 11)) = 11 THEN '0'
            ELSE TO_CHAR(11 - MOD((TO_NUMBER(d8)*2 + TO_NUMBER(d7)*3 + TO_NUMBER(d6)*4 + TO_NUMBER(d5)*5 + TO_NUMBER(d4)*6 + TO_NUMBER(d3)*7 + TO_NUMBER(d2)*2 + TO_NUMBER(d1)*3), 11))
        END AS dv,
        n1.val || ' ' || n2.val AS nombres,
        ap.val AS apellido_paterno,
        am.val AS apellido_materno,
        TO_DATE('1998-01-10', 'YYYY-MM-DD') + (MOD(rbe.idx * 37, 3600)) AS fecha_nacimiento,
        ((MOD(rbe.idx - 1, 15) + 1) * 100) AS id_carrera
    FROM rut_base_est rbe
    JOIN nombres_1 n1 ON n1.id = (MOD(rbe.idx * 7, 30) + 1)
    JOIN nombres_2 n2 ON n2.id = (MOD(rbe.idx * 13, 30) + 1)
    JOIN apellidos_p ap ON ap.id = (MOD(rbe.idx * 19, 40) + 1)
    JOIN apellidos_m am ON am.id = (MOD(rbe.idx * 23, 40) + 1)
)
SELECT run, dv, nombres, apellido_paterno, apellido_materno, fecha_nacimiento, id_carrera
FROM estudiantes_calculados;

-- 2.6 MALLA CURRICULAR (600 REGISTROS: 15 CARRERAS × 40 ASIGNATURAS)
INSERT INTO malla_curricular (id_carrera, id_asignatura, nivel_semestre)
WITH carreras AS (
    SELECT (LEVEL * 100) AS id_carr, LEVEL AS num_carr 
    FROM dual CONNECT BY LEVEL <= 15
),
slots AS (
    SELECT LEVEL AS slot_num 
    FROM dual CONNECT BY LEVEL <= 40
),
combinaciones AS (
    SELECT 
        c.id_carr AS id_carrera,
        (MOD((c.num_carr * 7) + s.slot_num - 1, 120) + 1) AS id_asignatura,
        CEIL(s.slot_num / 4) AS nivel_semestre
    FROM carreras c
    CROSS JOIN slots s
)
SELECT id_carrera, id_asignatura, nivel_semestre
FROM combinaciones
ORDER BY id_carrera, nivel_semestre, id_asignatura;

-- 2.7 BLOQUES HORARIOS (8 REGISTROS)
INSERT INTO bloque_horario (id_bloque, hora_inicio, hora_termino)
SELECT 1, '08:00', '09:20' FROM dual UNION ALL
SELECT 2, '09:30', '10:50' FROM dual UNION ALL
SELECT 3, '11:00', '12:20' FROM dual UNION ALL
SELECT 4, '12:30', '13:50' FROM dual UNION ALL
SELECT 5, '14:00', '15:20' FROM dual UNION ALL
SELECT 6, '15:30', '16:50' FROM dual UNION ALL
SELECT 7, '17:00', '18:20' FROM dual UNION ALL
SELECT 8, '18:30', '19:50' FROM dual;

-- 2.8 SECCIONES (150 REGISTROS CON SIGLAS COHERENTES)
INSERT INTO seccion (sigla_seccion, cupos_seccion, periodo_academico, id_asignatura, id_profesor, id_sala)
WITH lista_profesores AS (
    SELECT run_profesor, ROW_NUMBER() OVER (ORDER BY run_profesor) AS r_num
    FROM profesor
),
generador_secciones AS (
    SELECT 
        LEVEL AS num_sec,
        (MOD(LEVEL - 1, 120) + 1) AS id_asig,
        (MOD(LEVEL - 1, 60) + 1) AS idx_prof,
        (MOD(LEVEL - 1, 12) + 1) AS id_sala,
        CASE WHEN LEVEL <= 120 THEN 1 ELSE 2 END AS num_paralelo,
        CASE WHEN MOD(LEVEL, 3) = 0 THEN 35 WHEN MOD(LEVEL, 2) = 0 THEN 40 ELSE 30 END AS cupos
    FROM dual
    CONNECT BY LEVEL <= 150
)
SELECT 
    a.sigla_asignatura || '-0' || TO_CHAR(gs.num_paralelo) AS sigla_seccion,
    gs.cupos AS cupos_seccion,
    '2026-1' AS periodo_academico,
    gs.id_asig AS id_asignatura,
    lp.run_profesor AS id_profesor,
    gs.id_sala AS id_sala
FROM generador_secciones gs
JOIN asignatura a ON a.id_asignatura = gs.id_asig
JOIN lista_profesores lp ON lp.r_num = gs.idx_prof
ORDER BY gs.num_sec;

-- 2.9 HORARIOS (400 REGISTROS)
-- 3 módulos para las secciones 1 a 100 y 2 para el resto, sin dos clases a la vez
-- en la misma sala ni para el mismo profesor.
DECLARE
    v_puestos NUMBER;
    v_total   NUMBER;
    v_modulo  NUMBER;
    v_dia     NUMBER;
    v_bloque  NUMBER;
    v_ocupado NUMBER;
BEGIN
    FOR s IN (SELECT id_seccion, id_sala, id_profesor FROM seccion ORDER BY id_seccion) LOOP
        v_total   := CASE WHEN s.id_seccion <= 100 THEN 3 ELSE 2 END;
        v_puestos := 0;
        -- Recorre los 40 módulos de la semana desde un punto distinto en cada sección.
        FOR k IN 0 .. 39 LOOP
            EXIT WHEN v_puestos = v_total;
            v_modulo := MOD(s.id_seccion * 7 + k * 9, 40);
            v_dia    := TRUNC(v_modulo / 8) + 1;
            v_bloque := MOD(v_modulo, 8) + 1;

            SELECT COUNT(*) INTO v_ocupado
            FROM horario h
            JOIN seccion o ON o.id_seccion = h.id_seccion
            WHERE h.dia_semana = v_dia AND h.id_bloque = v_bloque
              AND (o.id_sala = s.id_sala OR o.id_profesor = s.id_profesor);

            IF v_ocupado = 0 THEN
                INSERT INTO horario (id_seccion, dia_semana, id_bloque)
                VALUES (s.id_seccion, v_dia, v_bloque);
                v_puestos := v_puestos + 1;
            END IF;
        END LOOP;

        IF v_puestos < v_total THEN
            RAISE_APPLICATION_ERROR(-20100, 'Sin módulos libres para la sección ' || s.id_seccion);
        END IF;
    END LOOP;
END;
/

-- 2.10 INSCRIPCIONES (4.500 REGISTROS)
-- Cada alumno toma 5 ramos (los primeros 500) o 4 (el resto), solo de la malla de su
-- carrera, en secciones con cupo y sin choques de horario.
DECLARE
    v_seccion NUMBER;
BEGIN
    FOR e IN (SELECT run_estudiante, id_carrera, ROW_NUMBER() OVER (ORDER BY run_estudiante) AS rn
              FROM estudiante ORDER BY run_estudiante) LOOP
        FOR slot IN 1 .. CASE WHEN e.rn <= 500 THEN 5 ELSE 4 END LOOP
            SELECT id_seccion INTO v_seccion
            FROM (
                SELECT s.id_seccion
                FROM seccion s
                JOIN sala sa ON sa.id_sala = s.id_sala
                JOIN malla_curricular m ON m.id_asignatura = s.id_asignatura AND m.id_carrera = e.id_carrera
                WHERE (SELECT COUNT(*) FROM inscripcion i WHERE i.id_seccion = s.id_seccion)
                      < LEAST(s.cupos_seccion, sa.capacidad)
                  AND NOT EXISTS (SELECT 1 FROM inscripcion i JOIN seccion s2 ON s2.id_seccion = i.id_seccion
                                  WHERE i.run_estudiante = e.run_estudiante AND s2.id_asignatura = s.id_asignatura)
                  AND NOT EXISTS (SELECT 1 FROM inscripcion i
                                  JOIN horario h1 ON h1.id_seccion = i.id_seccion
                                  JOIN horario h2 ON h2.id_seccion = s.id_seccion
                                       AND h2.dia_semana = h1.dia_semana AND h2.id_bloque = h1.id_bloque
                                  WHERE i.run_estudiante = e.run_estudiante)
                ORDER BY (SELECT COUNT(*) FROM inscripcion i WHERE i.id_seccion = s.id_seccion)
                         / LEAST(s.cupos_seccion, sa.capacidad),
                         MOD(s.id_seccion * 31 + e.rn * 17, 151)
            )
            WHERE ROWNUM = 1;

            INSERT INTO inscripcion (run_estudiante, id_seccion, fecha_inscripcion, nota_final)
            VALUES (e.run_estudiante, v_seccion,
                    DATE '2026-01-10' + MOD(e.rn + slot, 45),
                    CASE WHEN MOD(e.rn + slot, 10) = 0 THEN NULL
                         ELSE ROUND(3.2 + MOD(e.rn * 11 + slot * 7, 36) / 10, 1) END);
        END LOOP;
    END LOOP;
END;
/

-- =============================================================================
-- 3. CONFIRMACIÓN TRANSACCIONAL
-- =============================================================================
COMMIT;