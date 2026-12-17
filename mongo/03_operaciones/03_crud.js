// =============================================================================
// 03_crud.js - CRUD sobre itus_nosql con respuestas reales del servidor
// Requiere la semilla recien cargada (sincronizacion/oracle_a_mongo.sh): el cierre semestral
// modifica notas de la semilla, por eso el script lo comprueba al inicio.
// Repetible: limpia SOLO sus documentos de prueba, con filtros acotados:
//   estudiantes._id = "99999999" | auditoria.usuarioDb = "TEST_ITUS" |
//   bitacora.mensajeError que empieza con "[TEST ITUS]".
// Nunca usa deleteMany({}) ni drop.
// Uso (desde la raiz): mongosh --quiet mongodb://127.0.0.1:27017 mongo/03_crud.js
// =============================================================================
db = db.getSiblingDB("itus_nosql");

const RUN_TEST = "99999999";            // fuera del rango del poblado (20007391..27391000)
const USR_TEST = "TEST_ITUS";
const MSG_TEST = /^\[TEST ITUS\]/;
const titulo = t => print("\n=== " + t + " ===");
const mostrar = (etq, v) => { print("-> " + etq); printjson(v); };

// Notas null de 2026-1 (para el cierre semestral)
const contarNotasNull = () => {
  const r = db.estudiantes.aggregate([
    { $unwind: "$inscripciones" },
    { $match: { "inscripciones.nota": null, "inscripciones.periodo": "2026-1" } },
    { $count: "n" }
  ]).toArray();
  return r.length ? r[0].n : 0;
};

// ---------------------------------------------------------------- PRE-CHECK --
titulo("0. Estado inicial y limpieza de documentos de prueba propios");
print("estudiantes: " + db.estudiantes.countDocuments({}) + " | notas null 2026-1: " + contarNotasNull());
if (db.estudiantes.countDocuments({}) < 1000 || contarNotasNull() !== 450) {
  throw new Error("La semilla no esta en su estado original. Ejecuta antes sincronizacion/oracle_a_mongo.sh");
}
mostrar("limpieza estudiantes de prueba", db.estudiantes.deleteMany({ _id: RUN_TEST }));
mostrar("limpieza auditoria de prueba", db.auditoria_inscripcion.deleteMany({ usuarioDb: USR_TEST }));
mostrar("limpieza bitacora de prueba", db.bitacora_errores.deleteMany({ mensajeError: MSG_TEST }));

// ------------------------------------------------------------------- CREATE --
titulo("1. CREATE");
mostrar("insertOne estudiante nuevo (inscripciones vacias)", db.estudiantes.insertOne({
  _id: RUN_TEST,
  dv: "9",   // modulo 11 de 99999999
  nombres: "Estudiante Prueba",
  apellidoPaterno: "Demo",
  apellidoMaterno: "Itus",
  fechaNacimiento: new Date("2005-05-20T00:00:00Z"),
  carrera: { idCarrera: 100, nombre: "Ingeniería Civil Informática" },
  inscripciones: []
}));

mostrar("insertMany 2 eventos de auditoria", db.auditoria_inscripcion.insertMany([
  { fechaEvento: new Date(), usuarioDb: USR_TEST, operacionDml: "INSERT", tablaAfectada: "INSCRIPCION" },
  { fechaEvento: new Date(), usuarioDb: USR_TEST, operacionDml: "UPDATE", tablaAfectada: "INSCRIPCION" }
]));

// Sin FK automatica: se verifica a mano que el RUN y la seccion existan
const ID_SEC_RECHAZO = 7;
const existeRun = db.estudiantes.countDocuments({ _id: RUN_TEST });
const existeSec = db.estudiantes.countDocuments({ "inscripciones.idSeccion": ID_SEC_RECHAZO });
print("Verificacion manual de referencias -> RUN " + RUN_TEST + " existe: " + (existeRun === 1) +
      " | seccion " + ID_SEC_RECHAZO + " aparece en inscripciones de " + existeSec + " estudiantes");
if (existeRun !== 1 || existeSec === 0) throw new Error("Referencia invalida: no se inserta en bitacora_errores");
mostrar("insertOne rechazo simulado ORA-20001 en bitacora_errores", db.bitacora_errores.insertOne({
  runEstudiante: RUN_TEST,
  idSeccion: ID_SEC_RECHAZO,
  mensajeError: "[TEST ITUS] ORA-20001: Aforo superado: la seccion " + ID_SEC_RECHAZO + " no cuenta con vacantes disponibles.",
  fechaError: new Date()
}));

// --------------------------------------------------------------------- READ --
titulo("2. READ");
const RUN_CARTOLA = "20007391";   // estudiante n=1 del poblado
mostrar("findOne por _id (cartola)", db.estudiantes.findOne({ _id: RUN_CARTOLA }));

mostrar("find por carrera 100: proyeccion + sort apellidoPaterno + limit 5",
  db.estudiantes.find(
    { "carrera.idCarrera": 100 },
    { nombres: 1, apellidoPaterno: 1, "carrera.nombre": 1 }
  ).sort({ apellidoPaterno: 1, _id: 1 }).limit(5).toArray());

const filtroElem = { inscripciones: { $elemMatch: { siglaAsignatura: "INF1101", nota: { $gte: 6.0 } } } };
mostrar("find con $elemMatch (INF1101 con nota >= 6.0), limit 5",
  db.estudiantes.find(filtroElem, { nombres: 1, apellidoPaterno: 1 }).limit(5).toArray());
print("-> countDocuments con ese $elemMatch: " + db.estudiantes.countDocuments(filtroElem));

print("-> countDocuments total estudiantes: " + db.estudiantes.countDocuments({}));
print("-> countDocuments carrera 100: " + db.estudiantes.countDocuments({ "carrera.idCarrera": 100 }));
mostrar("inscripciones por estado (aggregate)", db.estudiantes.aggregate([
  { $unwind: "$inscripciones" },
  { $group: { _id: "$inscripciones.estado", n: { $sum: 1 } } },
  { $sort: { _id: 1 } }
]).toArray());

const resumenPlan = e => {
  const es = e.executionStats;
  return {
    stage: e.queryPlanner.winningPlan.stage + (e.queryPlanner.winningPlan.inputStage
      ? " > " + e.queryPlanner.winningPlan.inputStage.stage : ""),
    nReturned: es.nReturned,
    totalKeysExamined: es.totalKeysExamined,
    totalDocsExamined: es.totalDocsExamined,
    executionTimeMillis: es.executionTimeMillis
  };
};
mostrar("explain(executionStats) de la cartola (find por _id)",
  resumenPlan(db.estudiantes.find({ _id: RUN_CARTOLA }).explain("executionStats")));
mostrar("explain(executionStats) por siglaAsignatura + periodo (usa idx_asignatura_periodo)",
  resumenPlan(db.estudiantes.find({ "inscripciones.siglaAsignatura": "INF1101", "inscripciones.periodo": "2026-1" })
    .explain("executionStats")));

// ------------------------------------------------------------------- UPDATE --
titulo("3. UPDATE");
// Datos reales de la seccion desde la semilla (no se inventan)
const base = db.estudiantes.findOne({ "inscripciones.idSeccion": ID_SEC_RECHAZO }, { "inscripciones.$": 1 }).inscripciones[0];
const ID_INS_TEST = 900001;   // id propio de la prueba, fuera de 1..4500
mostrar("$push de una inscripcion al estudiante de prueba", db.estudiantes.updateOne(
  { _id: RUN_TEST },
  { $push: { inscripciones: {
      idInscripcion: ID_INS_TEST, periodo: base.periodo, idSeccion: base.idSeccion,
      siglaSeccion: base.siglaSeccion, siglaAsignatura: base.siglaAsignatura, asignatura: base.asignatura,
      nota: null, estado: "CONFIRMADA", fechaInscripcion: new Date()
  } } }
));
mostrar("$set con operador posicional inscripciones.$.nota = 5.5", db.estudiantes.updateOne(
  { _id: RUN_TEST, "inscripciones.idInscripcion": ID_INS_TEST },
  { $set: { "inscripciones.$.nota": 5.5 } }
));
mostrar("estado del estudiante de prueba tras $push + $set", db.estudiantes.findOne({ _id: RUN_TEST }));

print("\n-- Cierre semestral (equivale a pkg_gestion_inscripciones.prc_cierre_semestral) --");
const previo = contarNotasNull();
print("conteo previo de notas null en 2026-1: " + previo);
const cierre = db.estudiantes.updateMany(
  { inscripciones: { $elemMatch: { nota: null, periodo: "2026-1", estado: { $ne: "ANULADA" } } } },
  { $set: { "inscripciones.$[i].nota": 1.0 } },
  { arrayFilters: [{ "i.nota": null, "i.periodo": "2026-1", "i.estado": { $ne: "ANULADA" } }] }
);
mostrar("updateMany + arrayFilters", cierre);
print("conteo posterior de notas null en 2026-1: " + contarNotasNull());
print("(matchedCount/modifiedCount cuentan DOCUMENTOS estudiante, no inscripciones; el conteo de arriba es por inscripcion)");

print("\n-- Prueba sin coincidencias --");
mostrar("repetir el cierre: ya no queda ninguna nota null", db.estudiantes.updateMany(
  { inscripciones: { $elemMatch: { nota: null, periodo: "2026-1", estado: { $ne: "ANULADA" } } } },
  { $set: { "inscripciones.$[i].nota": 1.0 } },
  { arrayFilters: [{ "i.nota": null, "i.periodo": "2026-1", "i.estado": { $ne: "ANULADA" } }] }
));
mostrar("updateOne sobre un _id inexistente", db.estudiantes.updateOne(
  { _id: "00000000" }, { $set: { nombres: "No Existe" } }
));
print("matchedCount 0 NO es un error: el servidor respondio acknowledged:true; simplemente el filtro no encontro documentos (nada que hacer).");

// ------------------------------------------------------------------- DELETE --
titulo("4. DELETE");
mostrar("borrado logico: inscripciones.$.estado = ANULADA (como estado_inscripcion en Oracle)",
  db.estudiantes.updateOne(
    { _id: RUN_TEST, "inscripciones.idInscripcion": ID_INS_TEST },
    { $set: { "inscripciones.$.estado": "ANULADA" } }
  ));
mostrar("la inscripcion sigue en el documento, solo cambia el estado",
  db.estudiantes.findOne({ _id: RUN_TEST }, { inscripciones: 1 }));

mostrar("deleteOne del estudiante de prueba", db.estudiantes.deleteOne({ _id: RUN_TEST }));
print("Sin FK: la bitacora de prueba quedo huerfana -> docs con runEstudiante " + RUN_TEST + " sin estudiante: " +
      db.bitacora_errores.countDocuments({ runEstudiante: RUN_TEST }) + " (estudiante existe: " +
      (db.estudiantes.countDocuments({ _id: RUN_TEST }) === 1) + ")");

const nBit = db.bitacora_errores.countDocuments({ mensajeError: MSG_TEST });
print("conteo previo bitacora de prueba (filtro mensajeError ^[TEST ITUS]): " + nBit);
mostrar("deleteMany bitacora de prueba", db.bitacora_errores.deleteMany({ mensajeError: MSG_TEST }));
const nAud = db.auditoria_inscripcion.countDocuments({ usuarioDb: USR_TEST });
print("conteo previo auditoria de prueba (usuarioDb = TEST_ITUS): " + nAud);
mostrar("deleteMany auditoria de prueba", db.auditoria_inscripcion.deleteMany({ usuarioDb: USR_TEST }));

titulo("5. Conteos finales");
print("estudiantes: " + db.estudiantes.countDocuments({}) + " | auditoria_inscripcion: " +
      db.auditoria_inscripcion.countDocuments({}) + " | bitacora_errores: " + db.bitacora_errores.countDocuments({}));
