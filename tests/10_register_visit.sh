#!/usr/bin/env bash
# Proyecto: Guia interactiva del campus UPIIT
# Sprint 3: pruebas de register_visit (candidata 010) en una base DESECHABLE.
#
# Uso:
#   DATABASE_URL=postgresql://postgres:postgres@127.0.0.1:55432/postgres tests/10_register_visit.sh
#
# - PostgreSQL vacio: aplica tests/sql/supabase_shim.sql y 001, 002, 003, 006.
# - Supabase local (supabase start): usa sus migraciones ya aplicadas.
# - Aplica la candidata, ejecuta tests/10_register_visit.sql (ROLLBACK) y las
#   pruebas de concurrencia con conexiones independientes (borra sus datos).
# - Se niega a ejecutarse contra hosts que no sean locales.
# Requiere: bash y psql. El usuario de DATABASE_URL debe ser el propietario
# del esquema (postgres).
set -euo pipefail

: "${DATABASE_URL:?Define DATABASE_URL con una base PostgreSQL desechable}"
case "$DATABASE_URL" in
  *supabase.co*|*supabase.com*|*pooler.*) echo "Rechazado: parece un proyecto Supabase real." >&2; exit 2 ;;
esac
case "$DATABASE_URL" in
  *@localhost[:/]*|*@127.0.0.1[:/]*|*@\[::1\][:/]*) ;;
  *) [ "${ALLOW_NONLOCAL_TEST_DB:-}" = 1 ] || {
       echo "Rechazado: solo bases locales (ALLOW_NONLOCAL_TEST_DB=1 para otra base desechable)." >&2; exit 2; } ;;
esac

RAIZ=$(cd "$(dirname "$0")/.." && pwd)
PSQL=(psql "$DATABASE_URL" -X -q -v ON_ERROR_STOP=1)
q() { "${PSQL[@]}" -tAc "$1"; }

# 1. Esquema
if [ "$(q "select to_regclass('auth.users') is null")" = t ]; then
  "${PSQL[@]}" -f "$RAIZ/tests/sql/supabase_shim.sql"
fi
if [ "$(q "select to_regclass('public.visits') is null")" = t ]; then
  for m in 001_schema 002_auth 003_security 006_places_location; do
    "${PSQL[@]}" -f "$RAIZ/supabase/migrations/$m.sql"
  done
fi
"${PSQL[@]}" -f "$RAIZ/supabase/candidates/010_visit_registration.sql"

# 2. Pruebas funcionales (una transaccion con ROLLBACK)
"${PSQL[@]}" -f "$RAIZ/tests/10_register_visit.sql"

# 3. Concurrencia con conexiones independientes
# Sincronizacion verificable: una "compuerta" (bloqueo consultivo que mantiene
# el controlador) retiene la transaccion de la primera sesion; las esperas se
# comprueban en pg_locks / pg_stat_activity, nunca con pausas fijas.
TMP=$(mktemp -d)
GATE=424242
U=$(q "select gen_random_uuid()")    # usuario principal
U2=$(q "select gen_random_uuid()")   # otro usuario
U3=$(q "select gen_random_uuid()")   # usuario que se desactiva durante la espera
Q1=$(q "select gen_random_uuid()")
Q2=$(q "select gen_random_uuid()")
Q3=$(q "select gen_random_uuid()")   # lugar que se desactiva durante la espera
PIDS=()

limpiar() {
  for p in "${PIDS[@]:-}"; do [ -n "$p" ] && kill "$p" 2>/dev/null || true; done
  exec 3>&- 2>/dev/null || true
  q "delete from public.visits where user_id in ('$U', '$U2', '$U3');
     delete from public.places where id in ('$Q1', '$Q2', '$Q3');
     delete from auth.users where id in ('$U', '$U2', '$U3');" >/dev/null 2>&1 || true
  rm -rf "$TMP"
}
trap limpiar EXIT

q "insert into auth.users (id, email, raw_user_meta_data) values
     ('$U',  'conc-$U@test.invalid',  '{\"name\": \"Concurrencia\"}'),
     ('$U2', 'conc-$U2@test.invalid', '{\"name\": \"Concurrencia 2\"}'),
     ('$U3', 'conc-$U3@test.invalid', '{\"name\": \"Concurrencia 3\"}');
   insert into public.places (id, name, description, category, qr_code) values
     ('$Q1', 'Conc 1', '', 'laboratorio', 'conc-$Q1'),
     ('$Q2', 'Conc 2', '', 'laboratorio', 'conc-$Q2'),
     ('$Q3', 'Conc 3', '', 'laboratorio', 'conc-$Q3');" >/dev/null

falla() { echo "FALLO: $*" >&2; exit 1; }
# Espera una condicion (consulta que devuelve t), con limite de 10 s.
esperar() {
  for _ in $(seq 1 100); do [ "$(q "$2")" = t ] && return 0; sleep 0.1; done
  falla "tiempo agotado esperando: $1"
}
esperar_fin() {
  for _ in $(seq 1 100); do kill -0 "$2" 2>/dev/null || { wait "$2" || true; return 0; }; sleep 0.1; done
  falla "tiempo agotado esperando el fin de: $1"
}
# Termina o queda bloqueada (segun haya o no un bloqueo de fila que la retenga).
esperar_fin_o_bloqueo() {
  for _ in $(seq 1 100); do
    kill -0 "$2" 2>/dev/null || return 0
    [ "$(q "$(bloqueada "$1")")" = t ] && return 0
    sleep 0.1
  done
  falla "tiempo agotado esperando: $1"
}
bloqueada() { echo "select exists (select 1 from pg_stat_activity where application_name = '$1' and wait_event_type = 'Lock')"; }
cerrojos() { q "select count(*) from pg_locks where locktype = 'advisory' and objid <> $GATE"; }
compuerta() {
  echo "select pg_advisory_lock($GATE);" >&3
  esperar "compuerta" "select exists (select 1 from pg_locks l join pg_stat_activity s using (pid)
    where s.application_name = 'rv_ctl' and l.locktype = 'advisory' and l.objid = $GATE and l.granted)"
}
abrir() { echo "select pg_advisory_unlock($GATE);" >&3; }
estado() { cut -d' ' -f1 "$1"; }
idv() { cut -d' ' -f2 "$1"; }
sqlstate() { sed -nE 's/.*ERROR: +([0-9A-Z]{5}).*/\1/p' "$1.err" | head -1; }

# Sesion independiente: $1 nombre, $2 usuario (- = propietario, sin rol), $3 sql, $4 salida.
# Escribe "status visit_id" en $4 y el SQLSTATE de un error en $4.err.
sesion() {
  local rol=""
  [ "$2" != - ] && rol="select set_config('request.jwt.claim.sub', '$2', false) \\g /dev/null
set role authenticated;"
  PGAPPNAME="$1" psql "$DATABASE_URL" -X -q -tA -F ' ' -v ON_ERROR_STOP=1 >"$4" 2>"$4.err" <<SQL &
\\set VERBOSITY sqlstate
$rol
$3
SQL
  PIDS+=($!)
}
registro() { echo "select r ->> 'status', r ->> 'visit_id' from (select public.register_visit('$1', '$2') r) s;"; }
retener() { # $1 lugar, $2 metodo, $3 commit|rollback: registra y espera la compuerta dentro de la transaccion
  echo "begin;
$(registro "$1" "$2")
select pg_advisory_lock_shared($GATE) \\g /dev/null
$3;"
}

mkfifo "$TMP/ctl"
PGAPPNAME=rv_ctl psql "$DATABASE_URL" -X -q -v ON_ERROR_STOP=1 <"$TMP/ctl" >/dev/null &
PIDS+=($!)
exec 3>"$TMP/ctl"

# 3.1 Cinco solicitudes equivalentes: A registra y queda retenida; B1-B4 esperan a A.
compuerta
sesion rv_a "$U" "$(retener "$Q1" qr commit)" "$TMP/a"; PID_A=$!
esperar "A retenida" "$(bloqueada rv_a)"
[ "$(q "select count(*) from public.visits where user_id = '$U'")" = 0 ] || falla "la visita de A es visible antes del COMMIT"
PID_B=()
for i in 1 2 3 4; do sesion "rv_b$i" "$U" "$(registro "$Q1" qr)" "$TMP/b$i"; PID_B+=($!); done
esperar "B1-B4 bloqueadas por A" "select count(*) = 4 from pg_locks l join pg_stat_activity s using (pid)
  where s.application_name like 'rv_b%' and l.locktype = 'advisory' and not l.granted"

# 3.2 No equivalentes: otro lugar, otro metodo y otro usuario no esperan a A.
sesion rv_c "$U" "$(registro "$Q2" qr)" "$TMP/c"; esperar_fin "C (otro lugar)" $!
sesion rv_d "$U" "$(registro "$Q1" map)" "$TMP/d"; esperar_fin "D (otro metodo)" $!
sesion rv_e "$U2" "$(registro "$Q1" qr)" "$TMP/e"; esperar_fin "E (otro usuario)" $!
[ "$(q "$(bloqueada rv_a)")" = t ] || falla "A termino antes de abrir la compuerta"
for f in c d e; do [ "$(estado "$TMP/$f")" = registered ] || falla "no equivalente $f: $(cat "$TMP/$f" "$TMP/$f.err")"; done
echo "CORRECTO: otro lugar, otro metodo y otro usuario registran sin esperar"

abrir
esperar_fin "A" "$PID_A"
for p in "${PID_B[@]}"; do esperar_fin "B" "$p"; done
[ "$(estado "$TMP/a")" = registered ] || falla "A: $(cat "$TMP/a" "$TMP/a.err")"
for i in 1 2 3 4; do
  [ "$(estado "$TMP/b$i")" = duplicate ] && [ "$(idv "$TMP/b$i")" = "$(idv "$TMP/a")" ] \
    || falla "B$i: $(cat "$TMP/b$i" "$TMP/b$i.err") (A=$(cat "$TMP/a"))"
done
[ "$(q "select count(*) from public.visits where user_id = '$U' and place_id = '$Q1' and method = 'qr'")" = 1 ] \
  || falla "las equivalentes concurrentes crearon mas de una visita"
[ "$(cerrojos)" = 0 ] || falla "quedan bloqueos consultivos tras el COMMIT"
echo "CORRECTO: 5 equivalentes -> 1 registered + 4 duplicate con el mismo visit_id; bloqueo liberado tras COMMIT"

# 3.3 ROLLBACK: la visita no persiste, el bloqueo se libera y la siguiente registra.
compuerta
sesion rv_r1 "$U" "$(retener "$Q2" ar rollback)
select count(*) from pg_locks where locktype = 'advisory' and pid = pg_backend_pid() and objid <> $GATE;" "$TMP/r1"; P1=$!
esperar "R1 retenida" "$(bloqueada rv_r1)"
sesion rv_r2 "$U" "$(registro "$Q2" ar)" "$TMP/r2"; P2=$!
esperar "R2 bloqueada por R1" "$(bloqueada rv_r2)"
abrir; esperar_fin R1 $P1; esperar_fin R2 $P2
[ "$(sed -n 2p "$TMP/r1")" = 0 ] || falla "R1 conserva bloqueos tras ROLLBACK"
[ "$(estado "$TMP/r2")" = registered ] || falla "R2 tras el ROLLBACK de R1: $(cat "$TMP/r2" "$TMP/r2.err")"
[ "$(q "select count(*) from public.visits where user_id = '$U' and place_id = '$Q2' and method = 'ar'")" = 1 ] \
  || falla "el ROLLBACK dejo una visita"
[ "$(cerrojos)" = 0 ] || falla "quedan bloqueos consultivos tras el ROLLBACK"
echo "CORRECTO: ROLLBACK sin visita persistente y con el bloqueo liberado"

# 3.4 / 3.5 Validaciones vigentes tras la espera: el lugar o el usuario se
# desactivan (y se confirma) mientras R2 espera el bloqueo de R1.
obsoleta() { # $1 etiqueta, $2 usuario, $3 lugar, $4 metodo, $5 sql de desactivacion, $6 sqlstate esperado
  compuerta
  sesion "rv_$1_1" "$2" "$(retener "$3" "$4" rollback)" "$TMP/$1_1"; local p1=$!
  esperar "$1: R1 retenida" "$(bloqueada "rv_$1_1")"
  sesion "rv_$1_2" "$2" "$(registro "$3" "$4")" "$TMP/$1_2"; local p2=$!
  esperar "$1: R2 bloqueada" "$(bloqueada "rv_$1_2")"
  sesion "rv_$1_u" - "$5" "$TMP/$1_u"; local pu=$!
  esperar_fin_o_bloqueo "rv_$1_u" $pu
  abrir; esperar_fin "$1 R1" $p1; esperar_fin "$1 R2" $p2; esperar_fin "$1 desactivacion" $pu
  [ -s "$TMP/$1_u.err" ] && falla "$1: la desactivacion fallo: $(cat "$TMP/$1_u.err")"
  [ "$(sqlstate "$TMP/$1_2")" = "$6" ] || falla "$1: R2 devolvio '$(cat "$TMP/$1_2" "$TMP/$1_2.err")', se esperaba $6"
  [ "$(q "select count(*) from public.visits where user_id = '$2' and place_id = '$3' and method = '$4'")" = 0 ] \
    || falla "$1: se registro una visita con una validacion obsoleta"
}
obsoleta lugar "$U" "$Q3" qr "update public.places set active = false where id = '$Q3';" P0002
echo "CORRECTO: un lugar desactivado durante la espera se rechaza (P0002)"
obsoleta usuario "$U3" "$Q1" ar "update public.profiles set active = false where id = '$U3';" 42501
echo "CORRECTO: un usuario desactivado durante la espera se rechaza (42501)"

# 3.6 Niveles de aislamiento: solo READ COMMITTED (el de PostgREST). En
# REPEATABLE READ o SERIALIZABLE la instantanea es anterior al bloqueo y no
# veria la visita recien confirmada; deben rechazarse sin registrar nada.
for nivel in "repeatable read" serializable; do
  sesion rv_iso "$U2" "begin isolation level $nivel;
$(registro "$Q2" map)
commit;" "$TMP/iso"; esperar_fin "aislamiento $nivel" $!
  [ "$(sqlstate "$TMP/iso")" = 0A000 ] || falla "$nivel: '$(cat "$TMP/iso" "$TMP/iso.err")', se esperaba 0A000"
done
compuerta
sesion rv_i1 "$U2" "$(retener "$Q2" qr commit)" "$TMP/i1"; P1=$!
esperar "I1 retenida" "$(bloqueada rv_i1)"
sesion rv_i2 "$U2" "begin isolation level repeatable read;
$(registro "$Q2" qr)
commit;" "$TMP/i2"; P2=$!
esperar_fin_o_bloqueo rv_i2 $P2
abrir; esperar_fin I1 $P1; esperar_fin I2 $P2
[ "$(q "select count(*) from public.visits where user_id = '$U2' and place_id = '$Q2' and method = 'qr'")" = 1 ] \
  || falla "REPEATABLE READ concurrente creo una visita duplicada"
[ "$(q "select count(*) from public.visits where user_id = '$U2' and method = 'map'")" = 0 ] \
  || falla "un nivel rechazado registro una visita"
echo "CORRECTO: REPEATABLE READ y SERIALIZABLE se rechazan (0A000) sin registrar"

echo "register_visit: todas las pruebas terminaron correctamente"
