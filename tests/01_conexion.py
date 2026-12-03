# Proyecto: Guia interactiva del campus UPIIT
# Sprint 1: Backend y autenticacion
# Prueba de conexion externa con Supabase

import os
from pathlib import Path
from getpass import getpass
from dotenv import load_dotenv
from supabase import create_client

# Cargar las variables de entorno
ruta_env = Path(__file__).resolve().parents[1] / ".env"
load_dotenv(ruta_env)

url = os.getenv("SUPABASE_URL")
key = os.getenv("SUPABASE_PUBLISHABLE_KEY")

if not url or not key:
    raise ValueError("Faltan las variables de conexion")

# Crear el cliente de Supabase
supabase = create_client(url, key)

print("=" * 55)
print("PRUEBA 01 - CONEXION Y AUTENTICACION")
print("=" * 55)

sesion_iniciada = False

try:
    # Solicitar las credenciales
    email = input("Correo: ")
    password = getpass("Contrasena: ")

    # Iniciar sesion
    respuesta = supabase.auth.sign_in_with_password({
        "email": email,
        "password": password
    })

    if not respuesta.user or not respuesta.session:
        raise Exception("No se pudo iniciar sesion")

    sesion_iniciada = True
    usuario = respuesta.user

    print("\n[CORRECTO] Conexion con Supabase")
    print("[CORRECTO] Inicio de sesion")
    print("Correo:", usuario.email)
    print("ID:", usuario.id)

    # Consultar el perfil del usuario
    respuesta_perfil = (
        supabase.table("profiles")
        .select("id, name, role, active")
        .eq("id", usuario.id)
        .single()
        .execute()
    )

    perfil = respuesta_perfil.data

    print("\n[CORRECTO] Perfil recuperado")
    print("Nombre:", perfil["name"])
    print("Rol:", perfil["role"])
    print("Activo:", perfil["active"])

    if not perfil["active"]:
        raise Exception("El usuario esta desactivado")

    # Consultar los lugares activos
    respuesta_lugares = (
        supabase.table("places")
        .select("name, zone, floor, qr_code")
        .eq("active", True)
        .order("name")
        .execute()
    )

    lugares = respuesta_lugares.data

    print("\n[CORRECTO] Consulta del catalogo")
    print("Total de lugares:", len(lugares))

    for i, lugar in enumerate(lugares, start=1):
        print(
            f"{i}. {lugar['name']} | "
            f"{lugar['zone']} | "
            f"{lugar['qr_code']}"
        )

    if len(lugares) == 21:
        print("\n[CORRECTO] Los 21 lugares estan disponibles")
    else:
        print("\n[AVISO] El catalogo no contiene 21 lugares")

    print("\nPruebas de consulta finalizadas.")

except Exception as error:
    print("\n[ERROR]", str(error))

finally:
    if sesion_iniciada:
        try:
            supabase.auth.sign_out({"scope": "local"})

            if supabase.auth.get_session() is None:
                print("[CORRECTO] Cierre de sesion")
            else:
                print("[ERROR] La sesion sigue activa")

        except Exception as error:
            print("[ERROR] Cierre de sesion:", str(error))