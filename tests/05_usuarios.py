
# Proyecto: Guia interactiva del campus UPIIT
# Sprint 1: Registro y estado de usuarios

import os
import sys
from pathlib import Path
from getpass import getpass

from dotenv import load_dotenv
from supabase import create_client
from postgrest.exceptions import APIError

load_dotenv(Path(__file__).resolve().parents[1] / ".env")

url = os.getenv("SUPABASE_URL")
key = os.getenv("SUPABASE_PUBLISHABLE_KEY")

resultados = []
cliente = create_client(url, key)


def verificar(nombre, condicion):
    resultados.append(bool(condicion))

    if condicion:
        print("[CORRECTO]", nombre)
    else:
        print("[FALLO]", nombre)


def consultar_perfil(id_usuario):
    return (
        cliente.table("profiles")
        .select("id, name, role, active")
        .eq("id", id_usuario)
        .single()
        .execute()
        .data
    )


print("=" * 55)
print("PRUEBA 05 - REGISTRO Y ESTADO DE USUARIOS")
print("=" * 55)

try:
    print("\n--- REGISTRO DE USUARIO ---")

    correo = input("Correo nuevo de prueba: ").strip()
    password = getpass("Nueva contrasena: ")

    respuesta = cliente.auth.sign_up({
        "email": correo,
        "password": password,
        "options": {
            "data": {
                "name": "Usuario temporal Joel"
            }
        }
    })

    if not respuesta.user:
        raise Exception("No se pudo registrar el usuario")

    if respuesta.user.identities == []:
        raise Exception("El correo podria estar registrado")

    id_usuario = respuesta.user.id

    verificar(
        "Registro de usuario recibido",
        bool(id_usuario)
    )

    print("ID del usuario:", id_usuario)

    if respuesta.session is None:
        print("\n[AVISO] Se requiere confirmar el correo")
        print("Revisa tu correo y confirma la cuenta.")
        input("Presiona Enter despues de confirmarla...")

    # Iniciar sesion con el usuario nuevo

    respuesta = cliente.auth.sign_in_with_password({
        "email": correo,
        "password": password
    })

    verificar(
        "Usuario nuevo puede iniciar sesion",
        respuesta.session is not None
    )

    if not respuesta.user or respuesta.user.id != id_usuario:
        raise Exception("El usuario no coincide con el registro")

    print("\n--- PERFIL AUTOMATICO ---")

    perfil = consultar_perfil(id_usuario)

    verificar(
        "Perfil creado automaticamente",
        perfil["id"] == id_usuario
    )

    verificar(
        "Nombre recuperado desde el registro",
        perfil["name"] == "Usuario temporal Joel"
    )

    verificar(
        "Rol predeterminado de visitante",
        perfil["role"] == "visitor"
    )

    verificar(
        "Usuario activo por defecto",
        perfil["active"] is True
    )

    # Actualizar nombre propio

    cliente.table("profiles").update({
        "name": "Usuario Joel actualizado"
    }).eq("id", id_usuario).execute()

    perfil = consultar_perfil(id_usuario)

    verificar(
        "Usuario puede actualizar su nombre",
        perfil["name"] == "Usuario Joel actualizado"
    )

    lugares = (
        cliente.table("places")
        .select("id")
        .eq("active", True)
        .execute()
        .data
    )

    verificar(
        "Usuario nuevo puede consultar el catalogo",
        len(lugares) == 21
    )

    print("\n--- DESACTIVACION DE USUARIO ---")

    print("\nEjecuta este SQL en Supabase:")
    print(
        "update public.profiles "
        "set active = false "
        f"where id = '{id_usuario}';"
    )

    input("\nPresiona Enter despues de ejecutar el SQL...")

    perfil = consultar_perfil(id_usuario)

    verificar(
        "Perfil marcado como inactivo",
        perfil["active"] is False
    )

    if perfil["active"] is not False:
        raise Exception("El usuario no fue desactivado")

    # Comprobar acceso con la cuenta inactiva

    tablas = [
        "places",
        "favorites",
        "visits",
        "events"
    ]

    for tabla in tablas:
        datos = (
            cliente.table(tabla)
            .select("*")
            .execute()
            .data
        )

        verificar(
            "Usuario inactivo sin acceso a " + tabla,
            len(datos) == 0
        )

    # Intentar modificar el nombre estando inactivo

    nombre_anterior = perfil["name"]

    cliente.table("profiles").update({
        "name": "Cambio no permitido"
    }).eq("id", id_usuario).execute()

    perfil = consultar_perfil(id_usuario)

    verificar(
        "Usuario inactivo no puede modificar su nombre",
        perfil["name"] == nombre_anterior
    )

    print("\n--- REACTIVACION DE USUARIO ---")

    print("\nEjecuta este SQL en Supabase:")
    print(
        "update public.profiles "
        "set active = true "
        f"where id = '{id_usuario}';"
    )

    input("\nPresiona Enter despues de ejecutar el SQL...")

    perfil = consultar_perfil(id_usuario)

    verificar(
        "Usuario reactivado correctamente",
        perfil["active"] is True
    )

    lugares = (
        cliente.table("places")
        .select("id")
        .eq("active", True)
        .execute()
        .data
    )

    verificar(
        "Usuario recupera acceso al catalogo",
        len(lugares) == 21
    )

except Exception as error:
    resultados.append(False)
    print("\n[ERROR]", str(error))

finally:
    try:
        if cliente.auth.get_session():
            cliente.auth.sign_out({"scope": "local"})

            verificar(
                "Cierre de sesion",
                cliente.auth.get_session() is None
            )

    except Exception as error:
        resultados.append(False)
        print("[ERROR] Cierre de sesion:", error)

    print("\n" + "=" * 55)
    print("RESULTADOS")
    print("Pruebas exitosas:", sum(resultados))
    print("Pruebas ejecutadas:", len(resultados))
    print("Pruebas fallidas:", len(resultados) - sum(resultados))
    print("Pruebas esperadas: 17")
    print("=" * 55)

sys.exit(0 if len(resultados) == 17 and all(resultados) else 1)
