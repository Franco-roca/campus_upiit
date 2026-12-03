
# Proyecto: Guia interactiva del campus UPIIT
# Sprint 1: Recuperacion de contrasena

import os
import sys
from pathlib import Path
from getpass import getpass
from urllib.parse import urlparse, parse_qs

from dotenv import load_dotenv
from supabase import create_client

load_dotenv(Path(__file__).resolve().parents[1] / ".env")

url = os.getenv("SUPABASE_URL")
key = os.getenv("SUPABASE_PUBLISHABLE_KEY")

cliente = create_client(url, key)
resultados = []


def verificar(nombre, condicion):
    resultados.append(bool(condicion))

    if condicion:
        print("[CORRECTO]", nombre)
    else:
        print("[FALLO]", nombre)


print("=" * 55)
print("PRUEBA 08 - RECUPERACION DE CONTRASENA")
print("=" * 55)

try:
    correo = input("Correo de prueba: ").strip()

    # Solicitar correo de recuperacion

    cliente.auth.reset_password_for_email(correo)

    verificar(
        "Solicitud de recuperacion aceptada",
        True
    )

    print("\nRevisa tu bandeja de correo.")
    print("Abre el enlace para restablecer la contrasena.")
    print("Copia la URL final de la barra del navegador.")

    enlace = getpass("\nPega la URL final aqui: ")

    fragmento = parse_qs(urlparse(enlace).fragment)

    access_token = fragmento.get(
        "access_token", [None]
    )[0]

    refresh_token = fragmento.get(
        "refresh_token", [None]
    )[0]

    tipo = fragmento.get("type", [None])[0]

    if not access_token or not refresh_token:
        raise Exception(
            "La URL no contiene los tokens necesarios"
        )

    if tipo != "recovery":
        raise Exception(
            "El enlace no corresponde a una recuperacion"
        )

    verificar(
        "Enlace de recuperacion recibido",
        True
    )

    # Recuperar la sesion del usuario

    respuesta = cliente.auth.set_session(
        access_token,
        refresh_token
    )

    if (
        not respuesta.user
        or not respuesta.session
        or respuesta.user.email.lower() != correo.lower()
    ):
        raise Exception("Sesion de recuperacion incorrecta")

    verificar(
        "Sesion de recuperacion establecida",
        True
    )

    # Solicitar nueva contrasena

    nueva = getpass("\nNueva contrasena: ")
    confirmacion = getpass("Confirmar contrasena: ")

    if nueva != confirmacion:
        raise Exception("Las contrasenas no coinciden")

    if len(nueva) < 12:
        raise Exception("Utiliza al menos 12 caracteres")

    cliente.auth.update_user({
        "password": nueva
    })

    verificar(
        "Contrasena actualizada correctamente",
        True
    )

    cliente.auth.sign_out({"scope": "local"})

    # Verificar inicio de sesion con la nueva contrasena

    respuesta = cliente.auth.sign_in_with_password({
        "email": correo,
        "password": nueva
    })

    verificar(
        "Inicio de sesion con la nueva contrasena",
        respuesta.session is not None
    )

    cliente.auth.sign_out({"scope": "local"})

    verificar(
        "Cierre de sesion",
        cliente.auth.get_session() is None
    )

except Exception as error:
    resultados.append(False)
    print("\n[ERROR]", type(error).__name__)
    print("Codigo:", getattr(error, "code", "No disponible"))
    print("Estado HTTP:", getattr(error, "status", "No disponible"))

    print("No compartas enlaces ni tokens de recuperacion.")

finally:
    if cliente.auth.get_session():
        cliente.auth.sign_out({"scope": "local"})

    print("\n" + "=" * 55)
    print("RESULTADOS")
    print("Pruebas exitosas:", sum(resultados))
    print("Pruebas ejecutadas:", len(resultados))
    print("Pruebas fallidas:", len(resultados) - sum(resultados))
    print("Pruebas esperadas: 6")
    print("=" * 55)

sys.exit(
    0 if len(resultados) == 6 and all(resultados)
    else 1
)
