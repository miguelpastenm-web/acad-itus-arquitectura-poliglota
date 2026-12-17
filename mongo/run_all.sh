#!/usr/bin/env bash
# Crea las colecciones, sincroniza desde Oracle y ejecuta las pruebas de MongoDB.
# Siempre usa el mongosh del contenedor, para no escribir en un MongoDB instalado en el equipo.
set -euo pipefail
cd "$(dirname "$0")/.."
MONGO="${CONTENEDOR_MONGO:-itus-mongo}"
correr() { docker exec -i -w /repo "$MONGO" mongosh --quiet "$1"; }
mkdir -p salidas
correr mongo/01_creacion/01_init.js          | tee salidas/mongo_init.txt
sincronizacion/oracle_a_mongo.sh             | tee salidas/sincronizacion.txt
correr mongo/03_operaciones/03_crud.js       > salidas/mongo_crud.txt
correr mongo/03_operaciones/04_validacion.js > salidas/mongo_validacion.txt
echo "OK: salidas en salidas/"
