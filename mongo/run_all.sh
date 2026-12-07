#!/usr/bin/env bash
# Ejecuta T1-T4 en orden y guarda la salida cruda en mongo/04_pruebas/resultados_mongo/. Repetible.
# Requiere el contenedor itus-mongo arriba en 127.0.0.1:27017 (T0).
set -euo pipefail
cd "$(dirname "$0")/.."
URI="mongodb://127.0.0.1:27017"
SALIDA="mongo/04_pruebas/resultados_mongo"
mkdir -p "$SALIDA"
python3 -I mongo/02_datos/02_seed_generar.py > "$SALIDA/02_seed_generar.txt" 2>&1
mongosh --quiet "$URI" mongo/01_creacion/01_init.js        > "$SALIDA/01_init.txt" 2>&1
mongosh --quiet "$URI" mongo/02_datos/02_seed_cargar.js    > "$SALIDA/02_seed_cargar.txt" 2>&1
mongosh --quiet "$URI" mongo/03_operaciones/03_crud.js       > "$SALIDA/03_crud.txt" 2>&1
mongosh --quiet "$URI" mongo/03_operaciones/04_validacion.js > "$SALIDA/04_validacion.txt" 2>&1
echo "OK: salidas en $SALIDA/"
