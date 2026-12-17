#!/usr/bin/env bash
# Reconstruye el esquema Oracle desde cero y se detiene ante cualquier error inesperado.
set -euo pipefail
cd "$(dirname "$0")/.."
ORACLE="${CONTENEDOR_ORACLE:-itus-oracle}"
ADMIN="system/${ORACLE_ADMIN_PWD:?define ORACLE_ADMIN_PWD}"
USUARIO="USER_UNIVERSIDAD/${ORACLE_USER_PWD:-CambiaEstaClave1*}"
mkdir -p salidas

# ejecutar <credencial> <script> <errores esperados en una base vacía>
ejecutar() {
  local salida="salidas/$(basename "$2" .sql).txt"
  printf 'SET SERVEROUTPUT ON\n@/scripts/%s\nEXIT\n' "$2" \
    | docker exec -i "$ORACLE" sqlplus -L "$1@//localhost:1521/XEPDB1" > "$salida" 2>&1
  if grep -E 'ORA-|PLS-|SP2-|compilation errors' "$salida" | grep -vE "$3" >&2; then
    echo "ERROR en $2 (ver $salida)" >&2
    exit 1
  fi
  echo "ok  $2"
}
ejecutar "$ADMIN"   02_creacion_y_poblado/01_CREACION_USUARIO.sql        'ORA-01918'
ejecutar "$USUARIO" 02_creacion_y_poblado/02_CREACION_POBLADO_TABLAS.sql 'ORA-00942'
ejecutar "$USUARIO" 02_creacion_y_poblado/05_AMPLIACION_DE_TABLAS.sql    '^$'
ejecutar "$USUARIO" 03_programas/pkg_gestion_inscripciones.sql           '^$'
ejecutar "$USUARIO" 03_programas/pkg_reportes_academicos.sql             '^$'
