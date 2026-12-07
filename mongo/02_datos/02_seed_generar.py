#!/usr/bin/env python3
"""
02_seed_generar.py - Opcion A de T2.
Lee oracle/02_creacion_y_poblado/02_CREACION_POBLADO_TABLAS.sql, replica la logica
determinista del poblado y genera mongo/02_datos/data/estudiantes.json (Extended JSON, fechas como $date).
Tambien verifica (y deja en la salida) carrera, asignatura, seccion, estudiante
e inscripcion contra lo que declara el SQL.

Uso: python3 -I mongo/02_datos/02_seed_generar.py   (desde la raiz del proyecto)
Sale con codigo != 0 si alguna verificacion falla.
"""
import json
import re
import sys
from datetime import date, timedelta
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent.parent
SQL = RAIZ / "oracle" / "02_creacion_y_poblado" / "02_CREACION_POBLADO_TABLAS.sql"
SALIDA = RAIZ / "mongo" / "02_datos" / "data"

texto = SQL.read_text(encoding="utf-8")
fallos = []


def check(desc, cond, detalle=""):
    estado = "OK " if cond else "FALLA"
    print(f"[{estado}] {desc}" + (f" -> {detalle}" if detalle else ""))
    if not cond:
        fallos.append(desc)


def seccion_sql(inicio, fin):
    i = texto.index(inicio)
    j = texto.index(fin, i)
    return texto[i:j]


# ---------------------------------------------------------------- carreras --
s_carr = seccion_sql("-- 2.1 CARRERAS", "-- 2.2 ASIGNATURAS")
carreras_sql = re.findall(r"SELECT\s+(\d+)(?:\s+AS\s+\w+)?,\s*'([^']+)'", s_carr)
carreras_sql = sorted((int(o), n) for o, n in carreras_sql)
# identity START WITH 100 INCREMENT BY 100, insercion ORDER BY orden
carrera = {orden * 100: nombre for orden, nombre in carreras_sql}
check("carrera: 15 filas (comentario 2.1)", len(carrera) == 15, len(carrera))
check("carrera: ids 100..1500 de 100 en 100",
      list(carrera) == [100 * k for k in range(1, 16)])
check("carrera: nombres unicos (UK_CARRERA_NOMBRE)", len(set(carrera.values())) == 15)

# -------------------------------------------------------------- asignaturas --
s_asig = seccion_sql("-- 2.2 ASIGNATURAS", "-- 2.3 SALAS")
patron_asig = re.compile(
    r"SELECT\s+'([^']+)'(?:\s+AS\s+\w+)?,\s*'([^']+)'(?:\s+AS\s+\w+)?,\s*'([^']+)'")
asig_lista = patron_asig.findall(s_asig)
# identity sin START: 1..120 en orden de insercion (UNION ALL sin ORDER BY)
asignatura = {i + 1: (sg, nom) for i, (sg, nom, _d) in enumerate(asig_lista)}
check("asignatura: 120 filas (comentario 2.2)", len(asignatura) == 120, len(asignatura))
check("asignatura: siglas unicas (UK_ASIG_SIGLA)",
      len({v[0] for v in asignatura.values()}) == 120)
check("asignatura: sigla <= 10 chars y nombre <= 100 chars",
      all(len(v[0]) <= 10 and len(v[1]) <= 100 for v in asignatura.values()))
check("asignatura: id 11 = INF1101 (ejemplo de referencia)", asignatura[11][0] == "INF1101",
      asignatura[11])

# ----------------------------------------------------------------- secciones --
s_sec = seccion_sql("-- 2.8 SECCIONES", "-- 2.9 HORARIOS")
check("seccion: 150 filas (CONNECT BY LEVEL <= 150)", "CONNECT BY LEVEL <= 150" in s_sec)
check("seccion: periodo '2026-1' unico", set(re.findall(r"'(\d{4}-\d)' AS periodo_academico", s_sec)) == {"2026-1"})
seccion = {}
for n in range(1, 151):
    id_asig = (n - 1) % 120 + 1
    paralelo = 1 if n <= 120 else 2
    cupos = 35 if n % 3 == 0 else (40 if n % 2 == 0 else 30)
    seccion[n] = {
        "sigla": f"{asignatura[id_asig][0]}-0{paralelo}",
        "cupos": cupos,
        "periodo": "2026-1",
        "idAsignatura": id_asig,
    }
check("seccion: siglas unicas por periodo (UK_SEC_SIGLA_PERIODO)",
      len({s["sigla"] for s in seccion.values()}) == 150)
check("seccion: cupos > 0 (CK_SECCION_CUPOS)", all(s["cupos"] > 0 for s in seccion.values()))
check("seccion: sigla <= 30 chars", all(len(s["sigla"]) <= 30 for s in seccion.values()))

# --------------------------------------------------------------- estudiantes --
s_est = seccion_sql("-- 2.5 ESTUDIANTES", "-- 2.6 MALLA")
cabeceras = ["nombres_1", "nombres_2", "apellidos_p", "apellidos_m"]
pos = [s_est.index(f"{c} AS (") for c in cabeceras] + [s_est.index("rut_base_est AS")]
listas = {}
for k, c in enumerate(cabeceras):
    bloque = s_est[pos[k]:pos[k + 1]]
    listas[c] = {int(i): v for i, v in re.findall(r"WHEN\s+(\d+)\s+THEN\s+'([^']+)'", bloque)}
check("estudiante: listas de nombres 30/30 y apellidos 40/40",
      [len(listas[c]) for c in cabeceras] == [30, 30, 40, 40],
      [len(listas[c]) for c in cabeceras])
check("estudiante: SQL usa 20000000 + LEVEL*7391 y 1000 filas",
      "20000000 + (LEVEL * 7391)" in s_est and "CONNECT BY LEVEL <= 1000" in s_est)


def dv_sql(run):
    """Formula literal del SQL: d8*2 + d7*3 + d6*4 + d5*5 + d4*6 + d3*7 + d2*2 + d1*3."""
    d = [int(c) for c in str(run).zfill(8)]
    suma = d[7]*2 + d[6]*3 + d[5]*4 + d[4]*5 + d[3]*6 + d[2]*7 + d[1]*2 + d[0]*3
    r = 11 - suma % 11
    return "K" if r == 10 else ("0" if r == 11 else str(r))


def dv_modulo11(run):
    """Algoritmo estandar modulo 11 (serie 2..7 de derecha a izquierda)."""
    suma, mult = 0, 2
    for c in reversed(str(run)):
        suma += int(c) * mult
        mult = 2 if mult == 7 else mult + 1
    r = 11 - suma % 11
    return "K" if r == 10 else ("0" if r == 11 else str(r))


estudiantes = []
dv_distintos = 0
for idx in range(1, 1001):
    run = 20000000 + idx * 7391
    dv = dv_sql(run)
    if dv != dv_modulo11(run):
        dv_distintos += 1
    nombres = f"{listas['nombres_1'][idx * 7 % 30 + 1]} {listas['nombres_2'][idx * 13 % 30 + 1]}"
    nac = date(1998, 1, 10) + timedelta(days=idx * 37 % 3600)
    id_carrera = ((idx - 1) % 15 + 1) * 100
    estudiantes.append({
        "idx": idx, "run": run, "dv": dv, "nombres": nombres,
        "ap": listas["apellidos_p"][idx * 19 % 40 + 1],
        "am": listas["apellidos_m"][idx * 23 % 40 + 1],
        "nac": nac, "id_carrera": id_carrera,
    })
check("estudiante: 1000 filas", len(estudiantes) == 1000)
check("estudiante: dv por formula del SQL == dv modulo 11 estandar (1000 RUN)",
      dv_distintos == 0, f"{dv_distintos} distintos")
check("estudiante: RUN unicos y de 8 digitos",
      len({e["run"] for e in estudiantes}) == 1000 and all(len(str(e["run"])) == 8 for e in estudiantes))
check("estudiante: id_carrera existe en carrera (FK_ESTUDIANTE_CARRERA)",
      all(e["id_carrera"] in carrera for e in estudiantes))
check("estudiante: nombres <= 100, apellidos <= 80 chars",
      all(len(e["nombres"]) <= 100 and len(e["ap"]) <= 80 and len(e["am"]) <= 80 for e in estudiantes))

# ------------------------------------------------------------- inscripciones --
s_ins = seccion_sql("-- 2.10 INSCRIPCIONES", "-- 3. CONFIRMACI")
check("inscripcion: SQL usa MOD(rn*7 + slot*13,150)+1 y 5/4 ramos (rn<=500 / >500)",
      "MOD((e.rn * 7) + (k.slot * 13), 150) + 1" in s_ins
      and "LEVEL <= 5" in s_ins and "LEVEL <= 4" in s_ins)
check("inscripcion: SQL usa nota 3.2 + MOD(rn*11 + slot*7,36)/10 y NULL si MOD(rn+slot,10)=0",
      "MOD(ti.rn * 11 + ti.slot * 7, 36) / 10.0" in s_ins and "MOD(ti.rn + ti.slot, 10) = 0" in s_ins)

id_ins = 0
total = 0
con_nota_null = 0
pares = set()
docs = []
for e in estudiantes:
    rn = e["idx"]
    ramos = 5 if rn <= 500 else 4
    inscs = []
    for slot in range(1, ramos + 1):
        id_ins += 1  # identity en orden de insercion (rn, slot) -> supuesto, ver RESUMEN
        id_sec = (rn * 7 + slot * 13) % 150 + 1
        fecha = date(2026, 1, 10) + timedelta(days=(rn + slot) % 45)
        if (rn + slot) % 10 == 0:
            nota = None
            con_nota_null += 1
        else:
            nota = (32 + (rn * 11 + slot * 7) % 36) / 10  # 3.2 + k/10, exacto a 1 decimal
        pares.add((e["run"], id_sec))
        sec = seccion[id_sec]
        sigla_asig, nom_asig = asignatura[sec["idAsignatura"]]
        inscs.append({
            "idInscripcion": id_ins,
            "periodo": sec["periodo"],
            "idSeccion": id_sec,
            "siglaSeccion": sec["sigla"],
            "siglaAsignatura": sigla_asig,
            "asignatura": nom_asig,
            "nota": nota,
            "estado": "CONFIRMADA",  # DEFAULT de estado_inscripcion (05_AMPLIACION)
            "fechaInscripcion": {"$date": fecha.isoformat() + "T00:00:00Z"},
        })
        total += 1
    docs.append({
        "_id": str(e["run"]),
        "dv": e["dv"],
        "nombres": e["nombres"],
        "apellidoPaterno": e["ap"],
        "apellidoMaterno": e["am"],
        "fechaNacimiento": {"$date": e["nac"].isoformat() + "T00:00:00Z"},
        "carrera": {"idCarrera": e["id_carrera"], "nombre": carrera[e["id_carrera"]]},
        "inscripciones": inscs,
    })

check("inscripcion: 4500 filas (comentario 2.10)", total == 4500, total)
check("inscripcion: unico (run_estudiante, id_seccion)", len(pares) == 4500)
notas = [i["nota"] for d in docs for i in d["inscripciones"] if i["nota"] is not None]
check("inscripcion: notas entre 1.0 y 7.0 (CK_INS_NOTA)", min(notas) >= 1.0 and max(notas) <= 7.0,
      f"min={min(notas)} max={max(notas)}")
check("inscripcion: id_seccion en 1..150 (FK_INS_SECCION)",
      all(1 <= i["idSeccion"] <= 150 for d in docs for i in d["inscripciones"]))
check("cruce: sigla/asignatura/carrera embebidas == catalogo parseado del SQL",
      all(i["siglaAsignatura"] == asignatura[seccion[i["idSeccion"]]["idAsignatura"]][0]
          and i["siglaSeccion"] == seccion[i["idSeccion"]]["sigla"]
          for d in docs for i in d["inscripciones"])
      and all(d["carrera"]["nombre"] == carrera[d["carrera"]["idCarrera"]] for d in docs))
print(f"\nResumen: estudiantes={len(docs)} inscripciones={total} "
      f"notas_null={con_nota_null} notas_con_valor={len(notas)} "
      f"carreras={len(carrera)} asignaturas={len(asignatura)} secciones={len(seccion)}")

SALIDA.mkdir(parents=True, exist_ok=True)
(SALIDA / "estudiantes.json").write_text(
    json.dumps(docs, ensure_ascii=False, indent=None), encoding="utf-8")
print(f"Escrito: {SALIDA / 'estudiantes.json'}")

if fallos:
    print(f"\n{len(fallos)} verificacion(es) fallaron -> considerar Opcion B (Oracle Free).")
    sys.exit(1)
print("\nTodas las verificaciones pasaron.")
