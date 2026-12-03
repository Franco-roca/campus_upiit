
# Proyecto: Guia interactiva del campus UPIIT
# Sprint 1: Integridad de datos y acceso anonimo

import os
import sys
from pathlib import Path
from getpass import getpass
from uuid import uuid4
from datetime import datetime, timedelta, timezone

from dotenv import load_dotenv
from supabase import create_client
from postgrest.exceptions import APIError

# Configuracion de Supabase
load_dotenv(Path(__file__).resolve().parents[1] / ".env")

url = os.getenv("SUPABASE_URL")
key = os.getenv("SUPABASE_PUBLISHABLE_KEY")

resultados = []

visitante = None
admin = None
anonimo = None

# Identificadores exclusivos para esta prueba
marca = "TEST-04-" + uuid4().hex
qr_base = marca + "-lugar"

id_lugar = str(uuid4())
id_evento_activo = str(uuid4())
id_evento_inactivo = str(uuid4())
id_evento_invalido = str(uuid4())

ids_eventos = [
    id_evento_activo,
    id_evento_inactivo,
    id_evento_invalido
]


def verificar(nombre, condicion):
    resultados.append(bool(condicion))

    if condicion:
        print("[CORRECTO]", nombre)
    else:
        print("[FALLO]", nombre)


def esperar_error(nombre, codigo, operacion):
    try:
        operacion()
        verificar(nombre, False)

    except APIError as error:
        verificar(nombre, str(error.code) == codigo)

        print("Codigo esperado:", codigo)
        print("Codigo recibido:", error.code)


def iniciar_sesion(correo):
    cliente = create_client(url, key)

    print("\nCuenta:", correo)
    password = getpass("Contrasena: ")

    respuesta = cliente.auth.sign_in_with_password({
        "email": correo,
        "password": password
    })

    return cliente, respuesta.user.id


print("=" * 55)
print("PRUEBA 04 - INTEGRIDAD Y ACCESO ANONIMO")
print("=" * 55)

try:
    visitante, id_visitante = iniciar_sesion(
        "visitante@campus.test"
    )

    admin, id_admin = iniciar_sesion(
        "admin@campus.test"
    )

    anonimo = create_client(url, key)

    # Datos validos para las pruebas de lugares

    lugar_base = {
        "name": marca,
        "description": "Registro temporal de integridad",
        "category": "Prueba",
        "zone": "exterior",
        "building": None,
        "floor": None,
        "latitude": None,
        "longitude": None,
        "map_x": 0.5,
        "map_y": 0.5,
        "active": False
    }

    # Crear un lugar temporal

    lugar = {
        **lugar_base,
        "id": id_lugar,
        "qr_code": qr_base
    }

    respuesta = (
        admin.table("places")
        .insert(lugar)
        .execute()
    )

    verificar(
        "Administrador crea lugar temporal",
        len(respuesta.data) == 1
    )

    print("\n--- VISIBILIDAD DE LUGARES ---")

    respuesta = (
        visitante.table("places")
        .select("id")
        .eq("id", id_lugar)
        .execute()
    )

    verificar(
        "Visitante no puede consultar lugares inactivos",
        len(respuesta.data) == 0
    )

    respuesta = (
        admin.table("places")
        .select("id")
        .eq("id", id_lugar)
        .execute()
    )

    verificar(
        "Administrador puede consultar lugares inactivos",
        len(respuesta.data) == 1
    )

    # Activar temporalmente el lugar

    admin.table("places").update({
        "active": True
    }).eq("id", id_lugar).execute()

    respuesta = (
        visitante.table("places")
        .select("id")
        .eq("id", id_lugar)
        .execute()
    )

    verificar(
        "Visitante puede consultar el lugar al activarse",
        len(respuesta.data) == 1
    )

    print("\n--- INTEGRIDAD DE LUGARES ---")

    esperar_error(
        "No se permiten codigos QR duplicados",
        "23505",
        lambda: admin.table("places")
        .insert({
            **lugar_base,
            "qr_code": qr_base
        })
        .execute()
    )

    # Valores que deben ser rechazados

    casos_invalidos = [
        ("latitude", 91, "Latitud fuera de rango"),
        ("longitude", 181, "Longitud fuera de rango"),
        ("map_x", 1.5, "Coordenada X fuera de rango"),
        ("map_y", -0.5, "Coordenada Y fuera de rango"),
        ("zone", "zona_invalida", "Zona inexistente"),
        ("floor", 5, "Planta inexistente")
    ]

    for campo, valor, nombre in casos_invalidos:

        datos_invalidos = {
            **lugar_base,
            "qr_code": marca + "-" + campo,
            campo: valor
        }

        esperar_error(
            nombre,
            "23514",
            lambda: admin.table("places")
            .insert(datos_invalidos)
            .execute()
        )

    print("\n--- PRUEBAS DE EVENTOS ---")

    inicio = datetime.now(timezone.utc) + timedelta(days=1)
    fin = inicio + timedelta(hours=2)

    evento_base = {
        "title": marca,
        "description": "Evento temporal de prueba",
        "place_id": id_lugar,
        "start_date": inicio.isoformat(),
        "end_date": fin.isoformat(),
        "created_by": id_admin
    }

    # Crear eventos activo e inactivo

    respuesta = (
        admin.table("events")
        .insert([
            {
                **evento_base,
                "id": id_evento_activo,
                "active": True
            },
            {
                **evento_base,
                "id": id_evento_inactivo,
                "active": False
            }
        ])
        .execute()
    )

    verificar(
        "Administrador puede crear eventos",
        len(respuesta.data) == 2
    )

    eventos = (
        visitante.table("events")
        .select("id")
        .in_("id", ids_eventos)
        .execute()
        .data
    )

    verificar(
        "Visitante solamente consulta el evento activo",
        {e["id"] for e in eventos} == {id_evento_activo}
    )

    eventos = (
        admin.table("events")
        .select("id")
        .in_("id", ids_eventos)
        .execute()
        .data
    )

    verificar(
        "Administrador consulta ambos eventos",
        {e["id"] for e in eventos} == {
            id_evento_activo,
            id_evento_inactivo
        }
    )

    esperar_error(
        "Visitante no puede crear eventos",
        "42501",
        lambda: visitante.table("events")
        .insert({
            **evento_base,
            "id": id_evento_invalido,
            "active": False
        })
        .execute()
    )

    # Limpiar si la insercion anterior fue permitida

    admin.table("events").delete().eq(
        "id", id_evento_invalido
    ).execute()

    esperar_error(
        "Evento rechaza fecha final anterior al inicio",
        "23514",
        lambda: admin.table("events")
        .insert({
            **evento_base,
            "id": id_evento_invalido,
            "active": False,
            "end_date": (
                inicio - timedelta(hours=1)
            ).isoformat()
        })
        .execute()
    )

    admin.table("events").delete().eq(
        "id", id_evento_invalido
    ).execute()

    esperar_error(
        "Evento rechaza lugar inexistente",
        "23503",
        lambda: admin.table("events")
        .insert({
            **evento_base,
            "id": id_evento_invalido,
            "active": False,
            "place_id": str(uuid4())
        })
        .execute()
    )

    # Comprobar actualizacion de eventos

    respuesta = (
        admin.table("events")
        .update({"active": False})
        .eq("id", id_evento_activo)
        .execute()
        .data
    )

    verificar(
        "Administrador puede desactivar eventos",
        len(respuesta) == 1
        and respuesta[0]["active"] is False
    )

    respuesta = (
        visitante.table("events")
        .select("id")
        .in_("id", ids_eventos)
        .execute()
        .data
    )

    verificar(
        "Visitante deja de ver el evento desactivado",
        len(respuesta) == 0
    )

    print("\n--- ACCESO SIN AUTENTICACION ---")

    tablas = [
        "profiles",
        "places",
        "favorites",
        "visits",
        "events"
    ]

    for tabla in tablas:
        esperar_error(
            "Acceso anonimo bloqueado en " + tabla,
            "42501",
            lambda: anonimo.table(tabla)
            .select("*")
            .limit(1)
            .execute()
        )

except Exception as error:
    resultados.append(False)
    print("\n[ERROR]", str(error))

finally:
    print("\n--- LIMPIEZA ---")

    if admin:
        try:
            # Eliminar exclusivamente los eventos de prueba

            admin.table("events").delete().in_(
                "id", ids_eventos
            ).execute()

            restantes = (
                admin.table("events")
                .select("id")
                .in_("id", ids_eventos)
                .execute()
                .data
            )

            verificar(
                "Eventos temporales eliminados",
                len(restantes) == 0
            )

        except Exception as error:
            resultados.append(False)
            print("[ERROR] Limpieza de eventos:", error)

        try:
            # Eliminar exclusivamente los lugares de esta prueba

            admin.table("places").delete().like(
                "qr_code", marca + "-%"
            ).execute()

            restantes = (
                admin.table("places")
                .select("id")
                .like("qr_code", marca + "-%")
                .execute()
                .data
            )

            verificar(
                "Lugares temporales eliminados",
                len(restantes) == 0
            )

        except Exception as error:
            resultados.append(False)
            print("[ERROR] Limpieza de lugares:", error)

        try:
            lugares = (
                admin.table("places")
                .select("id")
                .eq("active", True)
                .execute()
                .data
            )

            print("Lugares activos restantes:", len(lugares))

            verificar(
                "Catalogo original de 21 lugares conservado",
                len(lugares) == 21
            )

        except Exception as error:
            resultados.append(False)
            print("[ERROR] Consulta final:", error)

    for cliente in [visitante, admin]:
        if cliente:
            try:
                cliente.auth.sign_out({"scope": "local"})

            except Exception as error:
                resultados.append(False)
                print("[ERROR] Cierre de sesion:", error)

    print("\nIdentificador de prueba:", marca)

    print("\n" + "=" * 55)
    print("RESULTADOS")
    print("Pruebas exitosas:", sum(resultados))
    print("Pruebas ejecutadas:", len(resultados))
    print("Pruebas fallidas:", len(resultados) - sum(resultados))
    print("Pruebas esperadas: 27")
    print("=" * 55)

sys.exit(0 if len(resultados) == 27 and all(resultados) else 1)
