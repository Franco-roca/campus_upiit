# Proyecto: Guia interactiva del campus UPIIT
# Sprint 4 V2
# Responsable: Diego
# Integracion automatizada de modelos GLB en Supabase local

param(
    [Parameter(Mandatory = $true)]
    [string]$ModelsDir,

    [string]$IntegrationDir = "$HOME\campus_upiit-integracion"
)

$ErrorActionPreference = "Stop"

$gitBash = "C:\Program Files\Git\bin\bash.exe"

$modelos = @(
    "computadora.glb",
    "escritorio.glb",
    "microscopio-v2.glb",
    "osciloscopio.glb",
    "pendulo.glb"
)

Write-Host "========== INTEGRACION WEBAR LOCAL =========="

# Comprobar archivos necesarios

if (-not (Test-Path $gitBash -PathType Leaf)) {
    throw "Git Bash no esta instalado."
}

if (-not (Test-Path "$IntegrationDir\tests\sql\supabase_local.sh")) {
    throw "No se encontro el entorno de integracion."
}

$sqlPath = Join-Path $PSScriptRoot "integracion-modelos-local.sql"

if (-not (Test-Path $sqlPath -PathType Leaf)) {
    throw "No se encontro el script SQL."
}

# Validar cabeceras GLB

foreach ($modelo in $modelos) {

    $archivo = Join-Path $ModelsDir $modelo

    if (-not (Test-Path $archivo -PathType Leaf)) {
        throw "Archivo no encontrado: $modelo"
    }

    $bytes = [System.IO.File]::ReadAllBytes($archivo)

    if ($bytes.Length -lt 12 -or $bytes.Length -gt 20MB) {
        throw "Tamano no permitido: $modelo"
    }

    $firma = [System.Text.Encoding]::ASCII.GetString($bytes, 0, 4)
    $version = [BitConverter]::ToUInt32($bytes, 4)
    $longitud = [BitConverter]::ToUInt32($bytes, 8)

    if (
        $firma -ne "glTF" -or
        $version -ne 2 -or
        $longitud -ne $bytes.Length
    ) {
        throw "Cabecera GLB invalida: $modelo"
    }

    Write-Host "[OK] Cabecera GLB: $modelo" -ForegroundColor Green
}

# Comprobar que Docker sea local

if ($env:DOCKER_HOST) {
    throw "DOCKER_HOST externo no permitido."
}

$endpoint = docker context inspect --format '{{.Endpoints.docker.Host}}'

if ($LASTEXITCODE -ne 0 -or $endpoint -notmatch '^(npipe|unix)://') {
    throw "Se requiere un contexto Docker local."
}

# Verificar aislamiento y obtener configuracion

Push-Location $IntegrationDir

try {

    & $gitBash ./tests/sql/supabase_local.sh verificar

    if ($LASTEXITCODE -ne 0) {
        throw "No se pudo verificar el aislamiento."
    }

    $config = & $gitBash -lc 'npx -y supabase@3.5.0 status --workdir "$HOME/.cache/campus_upiit/supabase-local" -o env'

    if ($LASTEXITCODE -ne 0) {
        throw "Supabase local no esta disponible."
    }

}
finally {
    Pop-Location
}

$api = (($config | Where-Object {
    $_ -match '^API_URL='
}) -replace '^API_URL=', '').Trim('"')

$anon = (($config | Where-Object {
    $_ -match '^ANON_KEY='
}) -replace '^ANON_KEY=', '').Trim('"')

# Rechazar conexiones remotas

if ($api -ne "http://127.0.0.1:55421") {
    throw "Solo se permite Supabase local."
}

if ([string]::IsNullOrWhiteSpace($anon)) {
    throw "No se encontro la clave anon local."
}

# Recuperar credenciales locales

$clavePath = "$HOME\.cache\campus_upiit\supabase-local\.demo-password"

if (-not (Test-Path $clavePath -PathType Leaf)) {
    throw "Primero debes cargar los datos de integracion."
}

$clave = (Get-Content $clavePath -Raw).Trim()

# Autenticar administrador local

$sesion = Invoke-RestMethod `
    -Method Post `
    -Uri "$api/auth/v1/token?grant_type=password" `
    -MaximumRedirection 0 `
    -Headers @{ apikey = $anon } `
    -ContentType "application/json" `
    -Body (@{
        email = "integracion-admin@campus.test"
        password = $clave
    } | ConvertTo-Json)

$headers = @{
    apikey = $anon
    Authorization = "Bearer $($sesion.access_token)"
    "x-upsert" = "true"
}

Write-Host "`n========== CARGA DE MODELOS =========="

# Subir archivos y comprobar integridad

foreach ($modelo in $modelos) {

    $archivo = Join-Path $ModelsDir $modelo

    $url = "$api/storage/v1/object/place-models/campus/$modelo"

    $null = Invoke-WebRequest `
        -Uri $url `
        -Method Post `
        -Headers $headers `
        -ContentType "model/gltf-binary" `
        -InFile $archivo `
        -MaximumRedirection 0 `
        -UseBasicParsing

    $temporal = [System.IO.Path]::GetTempFileName()

    try {

        Invoke-WebRequest `
            -Uri "$api/storage/v1/object/public/place-models/campus/$modelo" `
            -OutFile $temporal `
            -MaximumRedirection 0 `
            -UseBasicParsing

        $hashOriginal = (
            Get-FileHash $archivo -Algorithm SHA256
        ).Hash

        $hashDescargado = (
            Get-FileHash $temporal -Algorithm SHA256
        ).Hash

        if ($hashOriginal -ne $hashDescargado) {
            throw "Error de integridad: $modelo"
        }

        Write-Host "[OK] $modelo - SHA-256 correcto" -ForegroundColor Green

    }
    finally {
        Remove-Item $temporal -ErrorAction SilentlyContinue
    }
}

Write-Host "`n========== ASOCIACION DE LUGARES =========="

# Ejecutar SQL en el contenedor local

$sql = Get-Content $sqlPath -Raw

docker exec supabase_db_campus_upiit `
    psql -U postgres -X -v ON_ERROR_STOP=1 -c $sql

if ($LASTEXITCODE -ne 0) {
    throw "Error al asociar los modelos."
}

Write-Host "`nIntegracion local completada correctamente." -ForegroundColor Green