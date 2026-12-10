#!/usr/bin/env bash
# Proyecto: Guia interactiva del campus UPIIT
# Supabase LOCAL y aislado para probar register_visit. Nunca se vincula a un
# proyecto remoto (sin `supabase link` ni `db push`).
#
# Uso: tests/sql/supabase_local.sh prepare|start|verificar|test|api|datos|limpiar-datos|python-test|historial|limpiar-usuario|flutter|renovacion|status|stop|reset
#   start   prepara el directorio de trabajo y levanta los servicios minimos
#   test    ejecuta tests/10_register_visit.sh y tests/11_admin_visit_stats.sql en el contenedor
#   api     register_visit y admin_visit_stats por PostgREST (tests/sql/api_*.mjs)
#   prepare genera la configuracion local sin iniciar contenedores
#   verificar comprueba el aislamiento de los puertos publicados
#   datos   datos ficticios de la prueba integral (tests/sql/datos_integracion.mjs); limpiar-datos los borra
#   flutter SupabaseVisitRepository y StatsController reales (mobile y web, *_local_integration_test.dart)
#   renovacion  renovacion real del token con jwt_expiry de 40 s (se restaura 3600 al salir)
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
WD="$HOME/.cache/campus_upiit/supabase-local"

if [ -n "${CAMPUS_SB_DIR:-}" ] && [ "$CAMPUS_SB_DIR" != "$WD" ]; then
  echo "Directorio de trabajo no autorizado." >&2
  exit 1
fi

if [ -n "${DOCKER_HOST:-}" ]; then
  echo "DOCKER_HOST externo no permitido." >&2
  exit 1
fi

ENDPOINT=$(docker context inspect --format '{{.Endpoints.docker.Host}}')

case "$ENDPOINT" in
  unix://*|npipe://*) ;;
  *)
    echo "Se requiere un contexto Docker local." >&2
    exit 1
    ;;
esac
command -v cygpath >/dev/null && WD=$(cygpath -m "$WD")
DB=supabase_db_campus_upiit
RED=campus_upiit_local

preparar_red() {
  if ! docker network inspect "$RED" >/dev/null 2>&1; then
    docker network create --driver bridge \
      --opt com.docker.network.bridge.host_binding_ipv4=127.0.0.1 \
      "$RED" >/dev/null
  fi

  local binding
  binding=$(docker network inspect "$RED"     --format '{{index .Options "com.docker.network.bridge.host_binding_ipv4"}}')

  if [ "$binding" != "127.0.0.1" ]; then
    echo "La red Docker no esta restringida a localhost." >&2
    exit 1
  fi
}
EXCLUIR=studio,imgproxy,edge-runtime,logflare,vector,supavisor,postgres-meta

editar_config() {
  local archivo="$1"
  shift
  local temporal
  temporal=$(mktemp "${archivo}.XXXXXX")
  if sed -E "$@" "$archivo" > "$temporal"; then
    mv "$temporal" "$archivo"
  else
    rm -f "$temporal"
    return 1
  fi
}

validar_rutas() {
  for ruta in "$HOME/.cache" "$HOME/.cache/campus_upiit" "$WD" "$WD/supabase" "$WD/supabase/config.jsonc" "$WD/supabase/migrations"; do
    if [ -L "$ruta" ]; then
      echo "Enlace simbolico no autorizado: $ruta" >&2
      exit 1
    fi
  done
}

validar_rutas

preparar() {
  mkdir -p "$WD"
  if [ ! -f "$WD/supabase/config.jsonc" ]; then
    (cd "$WD" && "${CLI[@]}" init --workdir "$WD" >/dev/null)
  fi
  local c="$WD/supabase/config.jsonc"
  editar_config "$c" \
    -e 's/"project_id": "[^"]*"/"project_id": "campus_upiit"/' \
    -e 's/(port": )543([0-9]{2})/\1554\2/' \
    -e 's/"inspector_port": 8083/"inspector_port": 55428/' \
    -e '/"seed": \{/,/\}/ s/"enabled": true/"enabled": false/' \
    -e 's/"jwt_expiry": [0-9]+/"jwt_expiry": 3600/'

  if [ -L "$WD" ] || [ -L "$WD/supabase" ] || [ -L "$WD/supabase/migrations" ]; then
    echo "Ruta de migraciones no autorizada." >&2
    exit 1
  fi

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

obtener_variables_locales() {
  local salida linea

  salida=$("${CLI[@]}" status --workdir "$WD" -o env)

  API_URL=""
  ANON_KEY=""

  while IFS= read -r linea; do
    case "$linea" in
      API_URL=*)
        API_URL=${linea#API_URL=}
        ;;
      ANON_KEY=*)
        ANON_KEY=${linea#ANON_KEY=}
        ;;
    esac
  done <<< "$salida"

  API_URL=${API_URL#\"}
  API_URL=${API_URL%\"}
  ANON_KEY=${ANON_KEY#\"}
  ANON_KEY=${ANON_KEY%\"}

  case "$API_URL" in
    http://127.0.0.1:55421|http://localhost:55421) ;;
    *)
      echo "API local no autorizada." >&2
      exit 1
      ;;
  esac

  if [ -z "$ANON_KEY" ]; then
    echo "No se obtuvo la clave anon local." >&2
    exit 1
  fi

  export API_URL ANON_KEY
}

verificar_aislamiento() {
  local contenedores puertos

  contenedores=$(docker ps --filter "name=campus_upiit" --format '{{.Names}}')

  if [ -z "$contenedores" ]; then
    echo "No se encontraron contenedores del proyecto." >&2
    return 1
  fi

  while IFS= read -r contenedor; do
    case "$contenedor" in
      supabase_*_campus_upiit) ;;
      *) continue ;;
    esac

    puertos=$(docker port "$contenedor") || return 1

    if [ -n "$puertos" ]; then
      if printf '%s\n' "$puertos" | grep -vE ' -> (127\.0\.0\.1|\[::1\]):[0-9]+$'; then
        echo "Puerto no restringido en $contenedor." >&2
        return 1
      fi
    fi
  done <<< "$contenedores"

  for servicio in kong db inbucket; do
    if ! docker port "supabase_${servicio}_campus_upiit" | grep -q '127.0.0.1:'; then
      echo "Publicacion local no confirmada: $servicio." >&2
      return 1
    fi
  done

  echo "Aislamiento de puertos Docker verificado."
}

case "${1:-}" in
  prepare)
    preparar
    echo "Configuracion local preparada correctamente."
    ;;
  start)
    preparar
    preparar_red
    "${CLI[@]}" start --workdir "$WD" -x "$EXCLUIR" --network-id "$RED"

    contenedor_local

    if ! verificar_aislamiento; then
      echo "Deteniendo Supabase por seguridad." >&2
      "${CLI[@]}" stop --workdir "$WD"
      exit 1
    fi

    docker exec -i "$DB" psql -U postgres -X -v ON_ERROR_STOP=1 \
      < "$RAIZ/supabase/provisioning/storage_buckets.sql"
    ;;
  verificar)
    contenedor_local
    verificar_aislamiento
    ;;
  test)
    contenedor_local
    verificar_aislamiento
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
    verificar_aislamiento
    # Claves LOCALES de esta instancia; no se imprimen ni se guardan.
    obtener_variables_locales
    API_URL=$API_URL ANON_KEY=$ANON_KEY DB_CONTAINER=$DB node "$RAIZ/tests/sql/api_register_visit.mjs"
    API_URL=$API_URL ANON_KEY=$ANON_KEY DB_CONTAINER=$DB node "$RAIZ/tests/sql/api_admin_visit_stats.mjs"
    ;;
  flutter)
    # Sprint 3: SupabaseVisitRepository y StatsController reales (mobile y web).
    contenedor_local
    verificar_aislamiento
    # Claves LOCALES de esta instancia; no se imprimen ni se guardan.
    obtener_variables_locales
    (cd "$RAIZ/mobile" && CAMPUS_SB_API_URL=$API_URL CAMPUS_SB_ANON_KEY=$ANON_KEY \
      flutter test test/visits/supabase_local_integration_test.dart)
    (cd "$RAIZ/web" && CAMPUS_SB_API_URL=$API_URL CAMPUS_SB_ANON_KEY=$ANON_KEY \
      flutter test test/stats_local_integration_test.dart)
    ;;
  renovacion)
    # Sprint 3: renovacion real del token. jwt_expiry de 40 s SOLO durante la
    # prueba; al salir (con o sin error) se restaura 3600 y se reinicia aislado.
    contenedor_local
    verificar_aislamiento
    c="$WD/supabase/config.jsonc"
    reiniciar_aislado() {
      validar_rutas
      "${CLI[@]}" stop --workdir "$WD" >/dev/null
      preparar_red
      "${CLI[@]}" start --workdir "$WD" -x "$EXCLUIR" --network-id "$RED" >/dev/null
      contenedor_local
      if ! verificar_aislamiento; then
        echo "Deteniendo Supabase por seguridad." >&2
        "${CLI[@]}" stop --workdir "$WD"
        exit 1
      fi
    }
    restaurar_jwt() {
      trap - EXIT
      editar_config "$c" -e 's/"jwt_expiry": [0-9]+/"jwt_expiry": 3600/'
      reiniciar_aislado
    }
    trap restaurar_jwt EXIT
    editar_config "$c" -e 's/"jwt_expiry": [0-9]+/"jwt_expiry": 40/'
    reiniciar_aislado
    obtener_variables_locales
    (cd "$RAIZ/mobile" && CAMPUS_SB_API_URL=$API_URL CAMPUS_SB_ANON_KEY=$ANON_KEY CAMPUS_SB_JWT_CORTO=1 \
      flutter test test/visits/supabase_token_renewal_test.dart)
    ;;
  datos|limpiar-datos)
    # Datos ficticios para la prueba integral (catalogo, usuarios, eventos y modelo 3D).
    contenedor_local
    verificar_aislamiento
    obtener_variables_locales
    archivo_clave="$WD/.demo-password"

    if [ -L "$archivo_clave" ]; then
      echo "Archivo de credenciales no autorizado." >&2
      exit 1
    fi

    if [ ! -f "$archivo_clave" ]; then
      (
        umask 077
        node -e "console.log(require('crypto').randomBytes(24).toString('hex'))" > "$archivo_clave"
      )
    fi

    chmod 600 "$archivo_clave"
    CAMPUS_DEMO_CLAVE=$(cat "$archivo_clave")
    export CAMPUS_DEMO_CLAVE

    accion=cargar; [ "$1" = limpiar-datos ] && accion=limpiar
    API_URL=$API_URL ANON_KEY=$ANON_KEY DB_CONTAINER=$DB node "$RAIZ/tests/sql/datos_integracion.mjs" $accion
    ;;
  python-test)
    contenedor_local
    verificar_aislamiento
    obtener_variables_locales

    archivo_clave="$WD/.demo-password"

    if [ -L "$archivo_clave" ] || [ ! -f "$archivo_clave" ]; then
      echo "Ejecuta primero la carga de datos ficticios." >&2
      exit 1
    fi

    export CAMPUS_LOCAL_URL="http://127.0.0.1:55421"
    export CAMPUS_LOCAL_ANON_KEY="$ANON_KEY"
    export CAMPUS_DEMO_CLAVE="$(cat "$archivo_clave")"

    if [ -x "$RAIZ/.venv/bin/python" ]; then
      PYTHON="$RAIZ/.venv/bin/python"
    elif [ -x "$RAIZ/.venv/Scripts/python.exe" ]; then
      PYTHON="$RAIZ/.venv/Scripts/python.exe"
    else
      echo "No se encontro el entorno virtual Python." >&2
      exit 1
    fi

    "$PYTHON" "$RAIZ/tests/test_config_local.py"

    case "${2:-}" in
      "")
        "$PYTHON" "$RAIZ/tests/ejecutar_local.py"
        ;;
      --solo)
        if [ "$#" -ne 3 ]; then
          echo "Indica una prueba autorizada." >&2
          exit 1
        fi

        "$PYTHON" "$RAIZ/tests/ejecutar_local.py" --solo "$3"
        ;;
      --incluir-recuperacion)
        "$PYTHON" "$RAIZ/tests/ejecutar_local.py" --incluir-recuperacion
        ;;
      *)
        echo "Argumento no autorizado." >&2
        exit 1
        ;;
    esac
    ;;
  historial)
    contenedor_local
    verificar_aislamiento

    docker exec -i "$DB" psql -U postgres -d postgres       -X -v ON_ERROR_STOP=1 < "$RAIZ/tests/09_historial.sql"
    ;;
  limpiar-usuario)
    contenedor_local
    verificar_aislamiento

    correo="${2:-}"

    if [[ ! "$correo" =~ ^test-(usuarios|recuperacion|rpc)-[a-f0-9]{32}@campus[.]test$ ]]; then
      echo "Correo temporal no autorizado." >&2
      exit 1
    fi

    docker exec -i "$DB" psql -U postgres -d postgres \
      -X -v ON_ERROR_STOP=1 \
      -v correo_temporal="$correo" \
      < "$RAIZ/tests/sql/limpiar_usuario_temporal.sql"
    ;;
  status)
    docker ps --filter "name=campus_upiit" \
      --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'
    ;;
  stop)   "${CLI[@]}" stop --workdir "$WD" ;;
  reset)  "${CLI[@]}" stop --workdir "$WD" --no-backup ;;
  *) sed -n 5,16p "$0"; exit 2 ;;
esac
