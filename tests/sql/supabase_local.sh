#!/usr/bin/env bash
# Proyecto: Guia interactiva del campus UPIIT
# Supabase LOCAL y aislado para probar register_visit. Nunca se vincula a un
# proyecto remoto (sin `supabase link` ni `db push`).
#
# Uso: tests/sql/supabase_local.sh start|test|api|flutter|renovacion|datos|limpiar-datos|status|stop|reset
#   start   prepara el directorio de trabajo y levanta los servicios minimos
#   test    ejecuta tests/10_register_visit.sh y tests/11_admin_visit_stats.sql en el contenedor
#   api     register_visit y admin_visit_stats por PostgREST (tests/sql/api_*.mjs)
#   flutter SupabaseVisitRepository y StatsController reales (mobile y web, *_local_integration_test.dart)
#   renovacion  renovacion real del token con jwt_expiry de 40 s (se restaura 3600 al salir)
#   datos   datos ficticios de la prueba integral (tests/sql/datos_integracion.mjs); limpiar-datos los borra
#   stop    detiene los contenedores y conserva el volumen
#   reset   detiene y BORRA el volumen de este proyecto (solo campus_upiit)
#
# - Directorio de trabajo FUERA del repositorio: $CAMPUS_SB_DIR
#   (por defecto ~/.cache/campus_upiit/supabase-local). Ahi viven config.jsonc
#   y la copia de las migraciones; nada de eso se versiona.
# - Migraciones copiadas: 001-008 del repositorio y las candidatas 010 y 011.
#   009_initial_admin.sql NO se copia: contiene credenciales heredadas y las
#   pruebas crean su propio administrador ficticio.
# - project_id campus_upiit: contenedores supabase_*_campus_upiit, puertos
#   55420-55429 (los 543xx por defecto quedan libres para otros proyectos).
set -euo pipefail
export MSYS_NO_PATHCONV=1  # Git Bash: no convertir rutas del contenedor (/tmp/...)

CLI=(npx -y supabase@3.5.0)
RAIZ=$(cd "$(dirname "$0")/../.." && { pwd -W 2>/dev/null || pwd; })
WD=${CAMPUS_SB_DIR:-$HOME/.cache/campus_upiit/supabase-local}
command -v cygpath >/dev/null && WD=$(cygpath -m "$WD")
DB=supabase_db_campus_upiit
EXCLUIR=studio,realtime,imgproxy,mailpit,edge-runtime,logflare,vector,supavisor,postgres-meta

preparar() {
  mkdir -p "$WD"
  if [ ! -f "$WD/supabase/config.jsonc" ]; then
    (cd "$WD" && "${CLI[@]}" init --workdir "$WD" >/dev/null)
  fi
  local c="$WD/supabase/config.jsonc"
  sed -i -E \
    -e 's/"project_id": "[^"]*"/"project_id": "campus_upiit"/' \
    -e 's/(port": )543([0-9]{2})/\1554\2/' \
    -e 's/"inspector_port": 8083/"inspector_port": 55428/' \
    -e '/"seed": \{/,/\}/ s/"enabled": true/"enabled": false/' \
    "$c"
  rm -rf "$WD/supabase/migrations"
  mkdir -p "$WD/supabase/migrations"
  for m in 001_schema 002_auth 003_security 004_storage 005_realtime 006_places_location 008_user_administration; do
    cp "$RAIZ/supabase/migrations/$m.sql" "$WD/supabase/migrations/"
  done
  cp "$RAIZ/supabase/candidates/010_visit_registration.sql" "$WD/supabase/migrations/"
  cp "$RAIZ/supabase/candidates/011_admin_visit_stats.sql" "$WD/supabase/migrations/"
}

# Solo se opera contra el contenedor local de este proyecto.
contenedor_local() {
  docker inspect -f '{{.State.Running}}' "$DB" 2>/dev/null | grep -q true \
    || { echo "No esta en marcha $DB (ejecuta: $0 start)" >&2; exit 1; }
}

case "${1:-}" in
  start)
    preparar
    "${CLI[@]}" start --workdir "$WD" -x "$EXCLUIR"
    ;;
  test)
    contenedor_local
    docker exec "$DB" rm -rf /tmp/campus
    docker exec "$DB" mkdir -p /tmp/campus/tests/sql /tmp/campus/supabase/candidates
    docker cp "$RAIZ/tests/10_register_visit.sh" "$DB:/tmp/campus/tests/"
    docker cp "$RAIZ/tests/10_register_visit.sql" "$DB:/tmp/campus/tests/"
    docker cp "$RAIZ/supabase/candidates/010_visit_registration.sql" "$DB:/tmp/campus/supabase/candidates/"
    docker exec -e DATABASE_URL=postgresql://postgres:postgres@127.0.0.1:5432/postgres "$DB" \
      bash /tmp/campus/tests/10_register_visit.sh
    docker cp "$RAIZ/supabase/candidates/011_admin_visit_stats.sql" "$DB:/tmp/campus/supabase/candidates/"
    docker cp "$RAIZ/tests/11_admin_visit_stats.sql" "$DB:/tmp/campus/tests/"
    docker exec "$DB" psql -U postgres -X -q -v ON_ERROR_STOP=1 -f /tmp/campus/supabase/candidates/011_admin_visit_stats.sql
    docker exec "$DB" psql -U postgres -X -q -v ON_ERROR_STOP=1 -f /tmp/campus/tests/11_admin_visit_stats.sql
    ;;
  api)
    contenedor_local
    # Claves LOCALES de esta instancia; no se imprimen ni se guardan.
    eval "$("${CLI[@]}" status --workdir "$WD" -o env | grep -E '^(API_URL|ANON_KEY)=')"
    API_URL=$API_URL ANON_KEY=$ANON_KEY DB_CONTAINER=$DB node "$RAIZ/tests/sql/api_register_visit.mjs"
    API_URL=$API_URL ANON_KEY=$ANON_KEY DB_CONTAINER=$DB node "$RAIZ/tests/sql/api_admin_visit_stats.mjs"
    ;;
  flutter)
    contenedor_local
    eval "$("${CLI[@]}" status --workdir "$WD" -o env | grep -E '^(API_URL|ANON_KEY)=')"
    (cd "$RAIZ/mobile" && CAMPUS_SB_API_URL=$API_URL CAMPUS_SB_ANON_KEY=$ANON_KEY       flutter test test/visits/supabase_local_integration_test.dart)
    (cd "$RAIZ/web" && CAMPUS_SB_API_URL=$API_URL CAMPUS_SB_ANON_KEY=$ANON_KEY flutter test test/stats_local_integration_test.dart)
    ;;
  renovacion)
    # jwt_expiry de 40 s SOLO durante la prueba; al salir se restaura 3600.
    contenedor_local
    c="$WD/supabase/config.jsonc"
    reiniciar() { "${CLI[@]}" stop --workdir "$WD" >/dev/null && "${CLI[@]}" start --workdir "$WD" -x "$EXCLUIR" >/dev/null; }
    trap 'sed -i -E "s/\"jwt_expiry\": [0-9]+/\"jwt_expiry\": 3600/" "$c"; reiniciar' EXIT
    sed -i -E 's/"jwt_expiry": [0-9]+/"jwt_expiry": 40/' "$c"
    reiniciar
    eval "$("${CLI[@]}" status --workdir "$WD" -o env | grep -E '^(API_URL|ANON_KEY)=')"
    (cd "$RAIZ/mobile" && CAMPUS_SB_API_URL=$API_URL CAMPUS_SB_ANON_KEY=$ANON_KEY CAMPUS_SB_JWT_CORTO=1       flutter test test/visits/supabase_token_renewal_test.dart)
    ;;
  datos|limpiar-datos)
    # Datos ficticios para la prueba integral (catalogo, usuarios, eventos y modelo 3D).
    contenedor_local
    eval "$("${CLI[@]}" status --workdir "$WD" -o env | grep -E '^(API_URL|ANON_KEY)=')"
    accion=cargar; [ "$1" = limpiar-datos ] && accion=limpiar
    API_URL=$API_URL ANON_KEY=$ANON_KEY DB_CONTAINER=$DB node "$RAIZ/tests/sql/datos_integracion.mjs" $accion
    ;;
  status) "${CLI[@]}" status --workdir "$WD" ;;
  stop)   "${CLI[@]}" stop --workdir "$WD" ;;
  reset)  "${CLI[@]}" stop --workdir "$WD" --no-backup ;;
  *) sed -n 5,12p "$0"; exit 2 ;;
esac
