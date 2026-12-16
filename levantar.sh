#!/usr/bin/env bash
# Levanta Oracle y MongoDB con Docker, espera a que esten listos y carga todo:
# esquema, poblado, ampliacion y paquetes PL/SQL en Oracle; colecciones, indices,
# datos y pruebas en MongoDB. Repetible: vuelve a crear todo desde cero.
set -euo pipefail
cd "$(dirname "$0")"
[ -f .env ] && set -a && . ./.env && set +a
export ORACLE_ADMIN_PWD="${ORACLE_ADMIN_PWD:-CambiaEstaClaveSystem1}"

docker compose up -d

esperar() {
  printf 'Esperando a %s' "$1"
  until [ "$(docker inspect -f '{{.State.Health.Status}}' "$1")" = healthy ]; do
    printf '.'; sleep 5
  done
  echo ' listo'
}
esperar itus-oracle
esperar itus-mongo

oracle/run_oracle_all.sh
mongo/run_all.sh

echo
echo "Oracle:  localhost:1521/XEPDB1  usuario USER_UNIVERSIDAD (clave en 01_CREACION_USUARIO.sql)"
echo "MongoDB: mongodb://127.0.0.1:27017  base itus_nosql"
