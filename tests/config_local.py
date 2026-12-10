# Proyecto: Guia interactiva del campus UPIIT
# Sprint 1 V2: Configuracion local para las pruebas

import os

import httpx

from supabase import (
    create_client as sdk_create_client,
    acreate_client as sdk_acreate_client
)

from supabase.lib.client_options import (
    SyncClientOptions,
    AsyncClientOptions
)

URL_LOCAL = "http://127.0.0.1:55421"

CORREO_ADMIN = "integracion-admin@campus.test"
CORREO_VISITANTE = "integracion-visitante@campus.test"


def aislar_conexiones():
    """Evitar proxies externos durante las pruebas locales."""
    variables = {
        "http_proxy",
        "https_proxy",
        "all_proxy",
        "ws_proxy",
        "wss_proxy",
        "no_proxy"
    }

    for nombre in list(os.environ):
        if nombre.lower() in variables:
            os.environ.pop(nombre, None)

    os.environ["NO_PROXY"] = "127.0.0.1,localhost,::1"
    os.environ["no_proxy"] = "127.0.0.1,localhost,::1"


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

    aislar_conexiones()
    return url, key, password

def validar_destino(url):
    if url != URL_LOCAL:
        raise RuntimeError("Destino no autorizado")

    aislar_conexiones()


def validar_peticion(peticion):
    if (
        peticion.url.scheme != "http"
        or peticion.url.host != "127.0.0.1"
        or peticion.url.port != 55421
    ):
        raise RuntimeError("Peticion HTTP fuera del entorno local")


async def validar_peticion_async(peticion):
    validar_peticion(peticion)


def create_client(url, key):
    validar_destino(url)

    http = httpx.Client(
        trust_env=False,
        follow_redirects=False,
        timeout=120,
        event_hooks={"request": [validar_peticion]}
    )

    return sdk_create_client(
        url,
        key,
        options=SyncClientOptions(httpx_client=http)
    )


async def acreate_client(url, key):
    validar_destino(url)

    http = httpx.AsyncClient(
        trust_env=False,
        follow_redirects=False,
        timeout=120,
        event_hooks={"request": [validar_peticion_async]}
    )

    return await sdk_acreate_client(
        url,
        key,
        options=AsyncClientOptions(httpx_client=http)
    )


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
