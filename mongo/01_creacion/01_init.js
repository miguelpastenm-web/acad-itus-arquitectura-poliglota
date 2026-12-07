// =============================================================================
// 01_init.js - ITUS NoSQL (base itus_nosql): colecciones, $jsonSchema e indices
// Repetible: crea la coleccion si no existe; si existe, solo actualiza validador
// (collMod). Nunca hace drop ni borra datos.
// Uso: mongosh --quiet mongodb://127.0.0.1:27017 mongo/01_init.js
// =============================================================================
db = db.getSiblingDB("itus_nosql");
print("Base de datos: " + db.getName());

const numero = ["int", "long", "double"];

// ---- 1. estudiantes --------------------------------------------------------
const esquemaEstudiantes = {
  bsonType: "object",
  required: ["_id", "dv", "nombres", "apellidoPaterno", "fechaNacimiento", "carrera", "inscripciones"],
  additionalProperties: false,
  properties: {
    _id: { bsonType: "string", pattern: "^[0-9]{7,8}$", description: "RUN sin dv, solo digitos" },
    dv: { bsonType: "string", pattern: "^[0-9K]$" },
    nombres: { bsonType: "string", minLength: 1, maxLength: 100 },
    apellidoPaterno: { bsonType: "string", minLength: 1, maxLength: 80 },
    apellidoMaterno: { bsonType: ["string", "null"], maxLength: 80 },
    fechaNacimiento: { bsonType: "date" },
    carrera: {
      bsonType: "object",
      required: ["idCarrera", "nombre"],
      additionalProperties: false,
      properties: {
        idCarrera: { bsonType: numero },
        nombre: { bsonType: "string", minLength: 1, maxLength: 100 }
      }
    },
    inscripciones: {
      bsonType: "array",
      items: {
        bsonType: "object",
        required: ["idInscripcion", "periodo", "idSeccion", "siglaSeccion", "siglaAsignatura",
                   "asignatura", "nota", "estado", "fechaInscripcion"],
        additionalProperties: false,
        properties: {
          idInscripcion: { bsonType: numero },
          periodo: { bsonType: "string", pattern: "^[0-9]{4}-[12]$" },
          idSeccion: { bsonType: numero },
          siglaSeccion: { bsonType: "string", maxLength: 30 },
          siglaAsignatura: { bsonType: "string", maxLength: 10 },
          asignatura: { bsonType: "string", maxLength: 100 },
          nota: { bsonType: ["double", "int", "null"], minimum: 1.0, maximum: 7.0 },
          estado: { enum: ["CONFIRMADA", "ANULADA", "PENDIENTE"] },
          fechaInscripcion: { bsonType: "date" }
        }
      }
    }
  }
};

// ---- 2. auditoria_inscripcion ---------------------------------------------
// Refleja lo que guarda Oracle: trigger a nivel de sentencia, sin run ni seccion.
const esquemaAuditoria = {
  bsonType: "object",
  required: ["fechaEvento", "usuarioDb", "operacionDml"],
  additionalProperties: false,
  properties: {
    _id: { bsonType: "objectId" },
    fechaEvento: { bsonType: "date" },
    usuarioDb: { bsonType: "string", maxLength: 30 },
    operacionDml: { enum: ["INSERT", "UPDATE", "DELETE"] },
    tablaAfectada: { bsonType: "string", maxLength: 30 }
  }
};

// ---- 3. bitacora_errores ---------------------------------------------------
// runEstudiante e idSeccion son nullable en Oracle; son REFERENCIAS (sin FK automatica).
const esquemaBitacora = {
  bsonType: "object",
  required: ["mensajeError", "fechaError"],
  additionalProperties: false,
  properties: {
    _id: { bsonType: "objectId" },
    runEstudiante: { bsonType: ["string", "null"], pattern: "^[0-9]{7,8}$" },
    idSeccion: { bsonType: ["int", "long", "double", "null"] },
    mensajeError: { bsonType: "string", minLength: 1, maxLength: 400 },
    fechaError: { bsonType: "date" }
  }
};

function asegurarColeccion(nombre, esquema) {
  const validator = { $jsonSchema: esquema };
  const existe = db.getCollectionNames().includes(nombre);
  if (!existe) {
    printjson(db.createCollection(nombre, { validator, validationLevel: "strict", validationAction: "error" }));
  } else {
    printjson(db.runCommand({ collMod: nombre, validator, validationLevel: "strict", validationAction: "error" }));
  }
}

asegurarColeccion("estudiantes", esquemaEstudiantes);
asegurarColeccion("auditoria_inscripcion", esquemaAuditoria);
asegurarColeccion("bitacora_errores", esquemaBitacora);

// ---- Indices (createIndex es idempotente con el mismo nombre/definicion) ---
print("Indices:");
print(db.estudiantes.createIndex({ "carrera.idCarrera": 1 }, { name: "idx_carrera" }));
print(db.estudiantes.createIndex({ "inscripciones.siglaAsignatura": 1, "inscripciones.periodo": 1 }, { name: "idx_asignatura_periodo" }));
print(db.bitacora_errores.createIndex({ runEstudiante: 1, fechaError: -1 }, { name: "idx_run_fecha" }));
print(db.auditoria_inscripcion.createIndex({ fechaEvento: -1 }, { name: "idx_fecha_desc" }));

print("Colecciones: " + db.getCollectionNames().sort().join(", "));
