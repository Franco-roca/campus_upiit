# Proyecto: Guia interactiva del campus UPIIT
# Sprint 1 V2: Ejecutor de pruebas Python locales

import argparse
import subprocess
import sys
from pathlib import Path

from config_local import obtener_configuracion

parser = argparse.ArgumentParser()

parser.add_argument(
    "--incluir-recuperacion",
    action="store_true",
    help="Incluir la prueba interactiva de recuperacion"
)

args = parser.parse_args()

# Validar la configuracion antes de ejecutar pruebas.
obtener_configuracion()

carpeta = Path(__file__).resolve().parent

pruebas = [
    "01_conexion.py",
    "02_seguridad.py",
    "03_funcionalidades.py",
    "04_integridad.py",
    "05_usuarios.py",
    "06_storage.py",
    "07_realtime.py",
    "12_admin_usuarios.py"
]

if args.incluir_recuperacion:
    pruebas.append("08_recuperacion.py")

resultados = {}

for prueba in pruebas:
    print("\n" + "=" * 60, flush=True)
    print("EJECUTANDO:", prueba, flush=True)
    print("=" * 60, flush=True)

    try:
        resultado = subprocess.run(
            [sys.executable, str(carpeta / prueba)],
            cwd=carpeta.parent,
            timeout=600 if prueba.startswith("08_") else 300,
            check=False
        )

        resultados[prueba] = resultado.returncode == 0

    except subprocess.TimeoutExpired:
        resultados[prueba] = False
        print("[FALLO] Tiempo limite excedido")

    # No continuar si una prueba falla y puede dejar datos.
    if not resultados[prueba]:
        print("Ejecucion detenida. Revisar el entorno local.")
        break

print("\n" + "=" * 60)
print("RESUMEN GENERAL")
print("=" * 60)

for prueba in pruebas:
    estado = resultados.get(prueba)

    if estado is None:
        etiqueta = "NO EJECUTADA"
    elif estado:
        etiqueta = "CORRECTO"
    else:
        etiqueta = "FALLO"

    print(etiqueta, "-", prueba)

print("Scripts aprobados:", sum(resultados.values()))
print("Scripts ejecutados:", len(resultados))
print("Scripts pendientes:", len(pruebas) - len(resultados))

if not args.incluir_recuperacion:
    print("08_recuperacion.py: pendiente de ejecucion interactiva")

print("09_historial.sql: ejecutar por separado en PostgreSQL local")

sys.exit(
    0 if len(resultados) == len(pruebas)
    and all(resultados.values())
    else 1
)
