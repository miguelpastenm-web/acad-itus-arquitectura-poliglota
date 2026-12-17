#!/usr/bin/env bash
# Sincroniza Oracle (fuente de verdad) con MongoDB (copia de lectura). Se puede repetir.
set -euo pipefail
cd "$(dirname "$0")/.."
ORACLE="${CONTENEDOR_ORACLE:-itus-oracle}"
MONGO="${CONTENEDOR_MONGO:-itus-mongo}"
USUARIO="USER_UNIVERSIDAD/${ORACLE_USER_PWD:-CambiaEstaClave1*}@//localhost:1521/XEPDB1"

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
printf '@/scripts/05_sincronizacion/exportar_estudiantes.sql\nEXIT\n' \
  | docker exec -i "$ORACLE" sqlplus -S -L "$USUARIO" > "$tmp"
if grep -qE '^(ORA|SP2)-' "$tmp"; then grep -E '^(ORA|SP2)-' "$tmp" | head -5 >&2; exit 1; fi

docker exec -i "$MONGO" sh -c 'cat > /tmp/estudiantes.jsonl' < "$tmp"
docker exec -i -w /repo "$MONGO" mongosh --quiet mongo/02_sincronizacion/cargar.js
