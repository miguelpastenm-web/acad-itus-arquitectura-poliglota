// =============================================================================
// 02_seed_cargar.js - carga la semilla generada por 02_seed_generar.py
// (sin mongoimport en este equipo -> insertMany desde mongosh).
// Repetible: borra SOLO los documentos de la semilla (filtro _id $in) y reinserta.
// auditoria_inscripcion y bitacora_errores quedan vacias: el poblado Oracle no
// las puebla (el trigger se creo despues del poblado y nadie escribe en bitacora).
// Uso (desde la raiz): mongosh --quiet mongodb://127.0.0.1:27017 mongo/02_datos/02_seed_cargar.js
// =============================================================================
const fs = require("fs");
db = db.getSiblingDB("itus_nosql");

const docs = EJSON.parse(fs.readFileSync("mongo/02_datos/data/estudiantes.json", "utf8"));
print("Documentos en el archivo semilla: " + docs.length);

const ids = docs.map(d => d._id);
const previo = db.estudiantes.deleteMany({ _id: { $in: ids } });
print("Documentos de semilla previos borrados: " + previo.deletedCount);

let insertados = 0;
for (let i = 0; i < docs.length; i += 250) {
  const r = db.estudiantes.insertMany(docs.slice(i, i + 250), { ordered: true });
  insertados += Object.keys(r.insertedIds).length;
}
print("Insertados: " + insertados);

print("--- Conteos finales ---");
print("estudiantes: " + db.estudiantes.countDocuments({ _id: { $in: ids } }) + " (de la semilla) / " +
      db.estudiantes.countDocuments({}) + " (total en la coleccion)");
const agg = db.estudiantes.aggregate([
  { $group: { _id: null, estudiantes: { $sum: 1 }, inscripciones: { $sum: { $size: "$inscripciones" } } } }
]).toArray()[0];
print("inscripciones embebidas (total coleccion): " + agg.inscripciones);
print("inscripciones con nota null: " + db.estudiantes.aggregate([
  { $unwind: "$inscripciones" }, { $match: { "inscripciones.nota": null } }, { $count: "n" }
]).toArray()[0].n);
print("auditoria_inscripcion: " + db.auditoria_inscripcion.countDocuments({}));
print("bitacora_errores: " + db.bitacora_errores.countDocuments({}));
