// Carga en MongoDB los documentos exportados desde Oracle (uno por línea).
// Usa replaceOne con upsert: repetirla deja el mismo resultado.
const fs = require("fs");
const fecha = s => new Date(s + "T00:00:00Z");
const docs = fs.readFileSync("/tmp/estudiantes.jsonl", "utf8")
  .split("\n")
  .filter(l => l.startsWith("{"))
  .map(l => {
    const d = JSON.parse(l);
    d.fechaNacimiento = fecha(d.fechaNacimiento);
    d.inscripciones = d.inscripciones || [];   // estudiante sin inscripciones
    d.inscripciones.forEach(i => { i.fechaInscripcion = fecha(i.fechaInscripcion); });
    return d;
  });
if (docs.length === 0) throw new Error("Oracle no entregó estudiantes: no se cambia nada");

db = db.getSiblingDB("itus_nosql");
const r = db.estudiantes.bulkWrite(docs.map(d => ({ replaceOne: { filter: { _id: d._id }, replacement: d, upsert: true } })));
const total = db.estudiantes.aggregate([
  { $group: { _id: null, estudiantes: { $sum: 1 }, inscripciones: { $sum: { $size: "$inscripciones" } } } }
]).toArray()[0];
print("leídos: " + docs.length + " | nuevos: " + r.upsertedCount + " | actualizados: " + r.modifiedCount);
print("en MongoDB: " + total.estudiantes + " estudiantes, " + total.inscripciones + " inscripciones");
