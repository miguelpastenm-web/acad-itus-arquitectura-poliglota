#!/usr/bin/env bash
# Levanta Oracle y MongoDB, construye el esquema, sincroniza y ejecuta las pruebas.
# Repetible: vuelve a crear todo desde cero en Oracle.
set -euo pipefail
cd "$(dirname "$0")"
if [ -f .env ]; then set -a; . ./.env; set +a; fi
export ORACLE_ADMIN_PWD="${ORACLE_ADMIN_PWD:-CambiaEstaClaveSystem1}"

docker compose up -d
esperar() {
  printf 'Esperando a %s' "$1"
  for _ in $(seq 1 120); do
    [ "$(docker inspect -f '{{.State.Health.Status}}' "$1")" = healthy ] && { echo ' listo'; return; }
    printf '.'; sleep 5
  done
  echo ' no respondió; revisa: docker compose logs' >&2; exit 1
}
esperar "${CONTENEDOR_ORACLE:-itus-oracle}"
esperar "${CONTENEDOR_MONGO:-itus-mongo}"

oracle/run_oracle_all.sh
mongo/run_all.sh
echo
echo "Oracle:  localhost:1521/XEPDB1  usuario USER_UNIVERSIDAD (clave en 01_CREACION_USUARIO.sql)"
echo "MongoDB: mongodb://127.0.0.1:27017  base itus_nosql"
