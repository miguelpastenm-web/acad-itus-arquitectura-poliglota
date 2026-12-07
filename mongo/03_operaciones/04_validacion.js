// =============================================================================
// 04_validacion.js - pruebas del $jsonSchema (estilo Guia 2)
// Negativas: deben fallar con "Document failed validation".
// Positiva: debe insertarse; se borra al final (filtro por _id propio).
// Uso (desde la raiz): mongosh --quiet mongodb://127.0.0.1:27017 mongo/04_validacion.js
// =============================================================================
db = db.getSiblingDB("itus_nosql");
const RUN = "99999998";   // distinto del 99999999 de 03_crud.js; fuera del poblado

const doc = (extra) => Object.assign({
  _id: RUN, dv: "7", nombres: "Validacion", apellidoPaterno: "Prueba", apellidoMaterno: "Esquema",
  fechaNacimiento: new Date("2004-01-01T00:00:00Z"),
  carrera: { idCarrera: 100, nombre: "Ingeniería Civil Informática" },
  inscripciones: []
}, extra);
const insc = (extra) => Object.assign({
  idInscripcion: 910001, periodo: "2026-1", idSeccion: 7, siglaSeccion: "INF1101-01",
  siglaAsignatura: "INF1101", asignatura: "Fundamentos de Programación Algorítmica",
  nota: 5.0, estado: "CONFIRMADA", fechaInscripcion: new Date("2026-01-15T00:00:00Z")
}, extra);

function intentar(descripcion, d, esperaFallo) {
  print("\n--- " + descripcion + " ---");
  try {
    const r = db.estudiantes.insertOne(d);
    print("Resultado: INSERTADO " + JSON.stringify(r));
    print(esperaFallo ? ">> INESPERADO: debia fallar" : ">> OK (esperado)");
  } catch (e) {
    print("Error (" + ((e.errorResponse && e.errorResponse.codeName) || e.codeName) + ", code " + e.code + "): " + e.message);
    print(esperaFallo ? ">> OK (esperado: rechazado)" : ">> INESPERADO: debia insertarse");
  }
}

print("Limpieza propia previa: " + JSON.stringify(db.estudiantes.deleteMany({ _id: RUN })));

intentar("NEGATIVA 1: nota 8.5 (fuera de 1.0-7.0)", doc({ inscripciones: [insc({ nota: 8.5 })] }), true);
intentar("NEGATIVA 2: estado invalido 'BORRADA'", doc({ inscripciones: [insc({ estado: "BORRADA" })] }), true);
intentar("NEGATIVA 3: nota como String ('5.0' con comillas)", doc({ inscripciones: [insc({ nota: "5.0" })] }), true);
intentar("NEGATIVA 4: _id con letras (patron de digitos)", doc({ _id: "ABC12345" }), true);
intentar("NEGATIVA 5: falta campo requerido 'carrera'", (() => { const d = doc({}); delete d.carrera; return d; })(), true);
intentar("NEGATIVA 6: fechaNacimiento como String en vez de Date", doc({ fechaNacimiento: "2004-01-01" }), true);

intentar("POSITIVA: documento valido con nota null y estado PENDIENTE",
  doc({ inscripciones: [insc({ nota: null, estado: "PENDIENTE" })] }), false);

print("\n--- Auditoria y bitacora: una prueba negativa cada una ---");
try { db.auditoria_inscripcion.insertOne({ fechaEvento: new Date(), usuarioDb: "TEST_ITUS_VAL", operacionDml: "TRUNCATE" });
      print(">> INESPERADO: debia fallar"); }
catch (e) { print("operacionDml 'TRUNCATE' -> " + e.message + "  >> OK (esperado: rechazado)"); }
try { db.bitacora_errores.insertOne({ runEstudiante: RUN, idSeccion: 7, fechaError: new Date() });
      print(">> INESPERADO: debia fallar"); }
catch (e) { print("bitacora sin mensajeError -> " + e.message + "  >> OK (esperado: rechazado)"); }

print("\nLimpieza propia final: " + JSON.stringify(db.estudiantes.deleteOne({ _id: RUN })));
print("estudiantes en la coleccion: " + db.estudiantes.countDocuments({}));
