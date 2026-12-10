# Proyecto: Guia interactiva del campus UPIIT
# Sprint 1 V2: Ejecutor de pruebas Python locales

import argparse
import re
import subprocess
import sys
from pathlib import Path

from config_local import obtener_configuracion


parser = argparse.ArgumentParser()

parser.add_argument(
    "--incluir-recuperacion",
    action="store_true",
    help="Compatible con el ejecutor anterior"
)

parser.add_argument(
    "--solo",
    choices=[
        "07_realtime.py",
        "12_admin_usuarios.py",
        "08_recuperacion.py"
    ],
    help="Ejecutar una prueba individual"
)

args = parser.parse_args()

obtener_configuracion()

carpeta = Path(__file__).resolve().parent
raiz = carpeta.parent

ejecutor_sql = carpeta / "sql" / "supabase_local.sh"

pruebas = [
    "01_conexion.py",
    "02_seguridad.py",
    "03_funcionalidades.py",
    "04_integridad.py",
    "05_usuarios.py",
    "06_storage.py",
    "07_realtime.py",
    "12_admin_usuarios.py",
    "08_recuperacion.py"
]

if args.solo:
    pruebas = [args.solo]

patron = re.compile(
    r"^(?:Cuenta temporal|Cuenta ficticia):\s*"
    r"(test-(?:usuarios|recuperacion|rpc)-"
    r"[a-f0-9]{32}@campus\.test)\s*$",
    re.MULTILINE
)


def limpiar_usuarios(salida):

    correos = sorted(set(patron.findall(salida)))
    correcto = True

    for correo in correos:

        print("Limpiando cuenta temporal:", correo)

        try:
            resultado = subprocess.run(
                [
                    "bash",
                    str(ejecutor_sql),
                    "limpiar-usuario",
                    correo
                ],
                cwd=raiz,
                timeout=60,
                check=False
            )

            if resultado.returncode != 0:
                correcto = False

        except subprocess.TimeoutExpired:
            correcto = False

    return correcto


resultados = {}

for prueba in pruebas:

    print("\n" + "=" * 60, flush=True)
    print("EJECUTANDO:", prueba, flush=True)
    print("=" * 60, flush=True)

    salida = ""
    correcto = False

    try:
        resultado = subprocess.run(
            [
                sys.executable,
                "-u",
                str(carpeta / prueba)
            ],
            cwd=raiz,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            timeout=300,
            check=False
        )

        salida = resultado.stdout or ""
        correcto = resultado.returncode == 0

    except subprocess.TimeoutExpired as error:

        salida = error.stdout or ""

        if isinstance(salida, bytes):
            salida = salida.decode(
                "utf-8",
                errors="replace"
            )

        print("[FALLO] Tiempo limite excedido")

    print(salida, flush=True)

    limpieza = limpiar_usuarios(salida)

    if not limpieza:
        print("[FALLO] Limpieza de usuarios incompleta")

    resultados[prueba] = correcto and limpieza

    if not resultados[prueba]:
        print("Ejecucion detenida.")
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

print("09_historial.sql: ejecutar por separado")

sys.exit(
    0 if len(resultados) == len(pruebas)
    and all(resultados.values())
    else 1
)
