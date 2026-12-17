#!/usr/bin/env bash
# Dos sesiones intentan tomar el último cupo a la vez: solo una debe lograrlo.
set -euo pipefail
ORACLE="${CONTENEDOR_ORACLE:-itus-oracle}"
USUARIO="USER_UNIVERSIDAD/${ORACLE_USER_PWD:-CambiaEstaClave1*}@//localhost:1521/XEPDB1"
sql() { docker exec -i "$ORACLE" sqlplus -S -L "$USUARIO"; }

# Prepara una sección con un solo cupo libre y dos estudiantes que puedan tomarla.
datos=$(sql <<'SQL'
SET SERVEROUTPUT ON FEEDBACK OFF
DECLARE
    v_sec NUMBER := 150; v_cupos NUMBER; v_ocupados NUMBER; v_runs VARCHAR2(40);
BEGIN
    SELECT cupos_seccion INTO v_cupos FROM seccion WHERE id_seccion = v_sec;
    SELECT COUNT(*) INTO v_ocupados FROM inscripcion WHERE id_seccion = v_sec AND estado_inscripcion <> 'ANULADA';
    SELECT LISTAGG(run_estudiante, ' ') INTO v_runs FROM (
        SELECT e.run_estudiante FROM estudiante e
        WHERE NOT EXISTS (SELECT 1 FROM inscripcion i WHERE i.run_estudiante = e.run_estudiante AND i.id_seccion = v_sec)
          AND NOT EXISTS (SELECT 1 FROM inscripcion i
                          JOIN horario h1 ON h1.id_seccion = i.id_seccion
                          JOIN horario h2 ON h2.id_seccion = v_sec AND h2.dia_semana = h1.dia_semana AND h2.id_bloque = h1.id_bloque
                          WHERE i.run_estudiante = e.run_estudiante)
        ORDER BY e.run_estudiante FETCH FIRST 2 ROWS ONLY);
    UPDATE seccion SET cupos_seccion = v_ocupados + 1 WHERE id_seccion = v_sec;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE(v_sec || ' ' || v_cupos || ' ' || v_runs);
END;
/
EXIT
SQL
)
read -r SEC CUPOS RUN1 RUN2 <<< "$(echo $datos)"

a=$(mktemp); trap 'rm -f "$a"' EXIT
sql > "$a" <<SQL &
INSERT INTO inscripcion (run_estudiante, id_seccion) VALUES ($RUN1, $SEC);
BEGIN DBMS_SESSION.SLEEP(8); END;
/
COMMIT;
EXIT
SQL
sleep 3
segunda=$(printf 'INSERT INTO inscripcion (run_estudiante, id_seccion) VALUES (%s, %s);\nCOMMIT;\nEXIT\n' "$RUN2" "$SEC" | sql)
wait

resultado=$(printf "SET HEADING OFF FEEDBACK OFF\nSELECT COUNT(*) FROM inscripcion WHERE id_seccion = %s AND run_estudiante IN (%s, %s);\nDELETE FROM inscripcion WHERE id_seccion = %s AND run_estudiante IN (%s, %s);\nUPDATE seccion SET cupos_seccion = %s WHERE id_seccion = %s;\nCOMMIT;\nEXIT\n" \
  "$SEC" "$RUN1" "$RUN2" "$SEC" "$RUN1" "$RUN2" "$CUPOS" "$SEC" | sql | tr -d '[:space:]')

if [ "$resultado" = 1 ] && grep -q 'ORA-20001' <<< "$segunda"; then
  echo "concurrencia: OK (la segunda sesión esperó y fue rechazada con ORA-20001)"
else
  echo "concurrencia: FALLA ($resultado inscripciones para un cupo)"; exit 1
fi
