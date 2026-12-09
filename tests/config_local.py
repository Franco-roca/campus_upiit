# Proyecto: Guia interactiva del campus UPIIT
# Sprint 1 V2: Configuracion local para las pruebas

import os

from supabase import create_client

URL_LOCAL = "http://127.0.0.1:55421"

CORREO_ADMIN = "integracion-admin@campus.test"
CORREO_VISITANTE = "integracion-visitante@campus.test"

def obtener_configuracion():
    url = os.getenv("CAMPUS_LOCAL_URL", URL_LOCAL)
    key = os.getenv("CAMPUS_LOCAL_ANON_KEY")
    password = os.getenv("CAMPUS_DEMO_CLAVE")

    if url != URL_LOCAL:
        raise RuntimeError(
            "Solo se permite Supabase local."
        )

    if not key:
        raise RuntimeError(
            "Falta CAMPUS_LOCAL_ANON_KEY."
        )

    if not password or len(password) < 16:
        raise RuntimeError(
            "Falta una contrasena local valida."
        )

    return url, key, password

def crear_cliente():
    url, key, _ = obtener_configuracion()
    return create_client(url, key)

def iniciar_sesion(correo):
    if correo not in (
        CORREO_ADMIN,
        CORREO_VISITANTE
    ):
        raise ValueError("Cuenta de prueba no autorizada.")

    _, _, password = obtener_configuracion()
    cliente = crear_cliente()

    respuesta = cliente.auth.sign_in_with_password({
        "email": correo,
        "password": password
    })

    if not respuesta.user or not respuesta.session:
        raise RuntimeError("No se pudo iniciar sesion.")

    return cliente, respuesta.user.id
