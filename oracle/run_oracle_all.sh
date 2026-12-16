#!/usr/bin/env bash
# Reconstruye TODO el esquema Oracle desde cero (version v2) y guarda cada salida
# cruda en 05_pruebas/resultados_oracle/v2/. No modifica ningun .sql.
# Requiere el contenedor itus-oracle arriba (docker compose up -d) con la carpeta oracle/ montada en
# /scripts en solo lectura; docker-compose.yml ya lo hace.
#
# Orden: 01 (SYSTEM en XEPDB1; hace DROP USER ... CASCADE) -> 02 -> 05
#        -> pkg_gestion_inscripciones_v2 -> pkg_reportes_academicos_informe2
# Sobre la "/": los 5 scripts ya cierran sus bloques PL/SQL con "/" (los paquetes y
# triggers) o terminan en sentencias SQL simples (01, 02, 05). Agregar un "/" extra
# volveria a ejecutar la ultima sentencia (COMMIT / ALTER TABLE ...), asi que aqui
# NO se agrega. La "/" por stdin solo hace falta en 03 y 04 (ver pruebas).
set -euo pipefail
cd "$(dirname "$0")"

CONTENEDOR="itus-oracle"
SERVICIO="//localhost:1521/XEPDB1"
ADMIN="system/${ORACLE_ADMIN_PWD:?define ORACLE_ADMIN_PWD}"
USUARIO="USER_UNIVERSIDAD/${ORACLE_USER_PWD:-CambiaEstaClave1*}"
SALIDA="05_pruebas/resultados_oracle/v2"
mkdir -p "$SALIDA"

docker inspect -f '{{.State.Running}}' "$CONTENEDOR" | grep -q true \
  || { echo "El contenedor $CONTENEDOR no esta corriendo" >&2; exit 1; }

# ejecutar <credencial> <archivo-salida> <script en /scripts>
ejecutar() {
  printf 'SET SERVEROUTPUT ON\n@/scripts/%s\nEXIT\n' "$3" \
    | docker exec -i "$CONTENEDOR" sqlplus -L "$1@$SERVICIO" > "$2" 2>&1
  echo "$3 -> $2 (exit=$?)"
}

ejecutar "$ADMIN"   "$SALIDA/01_creacion_usuario.txt"        02_creacion_y_poblado/01_CREACION_USUARIO.sql
ejecutar "$USUARIO" "$SALIDA/02_creacion_poblado.txt"        02_creacion_y_poblado/02_CREACION_POBLADO_TABLAS.sql
ejecutar "$USUARIO" "$SALIDA/05_ampliacion.txt"              02_creacion_y_poblado/05_AMPLIACION_DE_TABLAS.sql
ejecutar "$USUARIO" "$SALIDA/06_pkg_gestion_v2.txt"          03_programas/pkg_gestion_inscripciones_v2.sql
ejecutar "$USUARIO" "$SALIDA/07_pkg_reportes_informe2.txt"   03_programas/pkg_reportes_academicos_informe2.sql
echo "OK: salidas en $SALIDA/"
