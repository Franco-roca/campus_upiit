
# Proyecto: Guia interactiva del campus UPIIT
# Sprint 1: Pruebas de Realtime

import sys
import asyncio
from uuid import uuid4
from datetime import datetime, timedelta, timezone

from config_local import acreate_client

from config_local import (
    obtener_configuracion,
    CORREO_ADMIN,
    CORREO_VISITANTE
)

url, key, clave_local = obtener_configuracion()

resultados = []

marca = "TEST-REALTIME-" + uuid4().hex

id_lugar = str(uuid4())
id_evento = str(uuid4())


def verificar(nombre, condicion):
    resultados.append(bool(condicion))

    if condicion:
        print("[CORRECTO]", nombre)
    else:
        print("[FALLO]", nombre)


async def iniciar_sesion(correo):

    cliente = await acreate_client(url, key)

    print("\nCuenta:", correo)
    password = clave_local

    respuesta = await cliente.auth.sign_in_with_password({
        "email": correo,
        "password": password
    })

    if not respuesta.user or not respuesta.session:
        raise RuntimeError("Sesion no iniciada")

    return cliente, respuesta


async def main():

    visitante = None
    admin = None
    canal = None

    conexion_lista = asyncio.Event()
    cambios = asyncio.Queue()

    def recibir_cambio(payload):
        datos = payload.get("data", payload)

        print(
            "[REALTIME] Cambio recibido:",
            datos.get("table"),
            datos.get("type") or datos.get("eventType"),
            flush=True
        )

        cambios.put_nowait(payload)

    def estado_suscripcion(estado, error=None):

        print("Estado del canal:", estado)

        valor = getattr(estado, "value", estado)

        if str(valor).upper() == "SUBSCRIBED":
            conexion_lista.set()

        if error:
            print("Error de suscripcion:", error)

    async def esperar_cambio(tabla, operacion, identificador):

        limite = asyncio.get_running_loop().time() + 30

        while True:

            restante = limite - asyncio.get_running_loop().time()

            if restante <= 0:
                return False

            try:
                payload = await asyncio.wait_for(
                    cambios.get(),
                    timeout=restante
                )

            except asyncio.TimeoutError:
                return False

            datos = payload.get("data", payload)

            tabla_recibida = datos.get("table")
            tipo = datos.get("type") or datos.get("eventType")

            registro = (
                datos.get("record")
                or datos.get("new")
                or {}
            )

            if (
                tabla_recibida == tabla
                and tipo == operacion
                and registro.get("id") == identificador
            ):

                print(
                    "Notificacion recibida:",
                    tabla_recibida,
                    tipo
                )

                return True

    print("=" * 55)
    print("PRUEBA 07 - REALTIME")
    print("=" * 55)

    try:

        visitante, sesion_visitante = await iniciar_sesion(
            CORREO_VISITANTE
        )

        admin, sesion_admin = await iniciar_sesion(
            CORREO_ADMIN
        )

        # Autenticar la conexion Realtime

        await visitante.realtime.set_auth(
            sesion_visitante.session.access_token
        )

        print("\n--- SUSCRIPCION REALTIME ---")

        canal = visitante.channel(marca)

        # Escuchar cambios de lugares y eventos

        canal.on_postgres_changes(
            "*",
            schema="public",
            table="places",
            filter=f"id=eq.{id_lugar}",
            callback=recibir_cambio
        )

        canal.on_postgres_changes(
            "*",
            schema="public",
            table="events",
            filter=f"id=eq.{id_evento}",
            callback=recibir_cambio
        )

        await canal.subscribe(estado_suscripcion)

        await asyncio.wait_for(
            conexion_lista.wait(),
            timeout=30
        )

        verificar(
            "Visitante conectado al canal Realtime",
            True
        )

        print("Estabilizando suscripcion Realtime...")
        await asyncio.sleep(2)

        print("\n--- REALTIME DE LUGARES ---")

        # Administrador publica un lugar temporal

        lugar = {
            "id": id_lugar,
            "name": marca,
            "description": "Lugar temporal para Realtime",
            "category": "Prueba",
            "zone": "exterior",
            "qr_code": marca,
            "active": True
        }

        await admin.table("places").insert(
            lugar
        ).execute()

        print("Administrador publico un lugar")

        verificar(
            "Visitante recibe INSERT de lugares",
            await esperar_cambio(
                "places",
                "INSERT",
                id_lugar
            )
        )

        # Administrador modifica el lugar

        await admin.table("places").update({
            "name": marca + "-ACTUALIZADO"
        }).eq("id", id_lugar).execute()

        print("Administrador actualizo el lugar")

        verificar(
            "Visitante recibe UPDATE de lugares",
            await esperar_cambio(
                "places",
                "UPDATE",
                id_lugar
            )
        )

        print("\n--- REALTIME DE EVENTOS ---")

        inicio = datetime.now(timezone.utc) + timedelta(days=1)
        fin = inicio + timedelta(hours=2)

        evento = {
            "id": id_evento,
            "title": marca,
            "description": "Evento temporal para Realtime",
            "place_id": id_lugar,
            "start_date": inicio.isoformat(),
            "end_date": fin.isoformat(),
            "active": True,
            "created_by": sesion_admin.user.id
        }

        await admin.table("events").insert(
            evento
        ).execute()

        print("Administrador publico un evento")

        verificar(
            "Visitante recibe INSERT de eventos",
            await esperar_cambio(
                "events",
                "INSERT",
                id_evento
            )
        )

        # Administrador modifica el evento

        await admin.table("events").update({
            "title": marca + "-ACTUALIZADO"
        }).eq("id", id_evento).execute()

        print("Administrador actualizo el evento")

        verificar(
            "Visitante recibe UPDATE de eventos",
            await esperar_cambio(
                "events",
                "UPDATE",
                id_evento
            )
        )

    except Exception as error:

        resultados.append(False)
        print("\n[ERROR]", repr(error))

    finally:

        print("\n--- LIMPIEZA ---")

        if canal and visitante:

            try:

                await visitante.remove_channel(canal)

                verificar(
                    "Canal Realtime eliminado",
                    canal not in visitante.get_channels()
                )

            except Exception as error:

                resultados.append(False)
                print("[ERROR] Canal:", error)

        if admin:

            try:

                await admin.table("events").delete().eq(
                    "id", id_evento
                ).execute()

                eventos = await admin.table("events").select(
                    "id"
                ).eq("id", id_evento).execute()

                verificar(
                    "Evento temporal eliminado",
                    len(eventos.data) == 0
                )

                await admin.table("places").delete().eq(
                    "id", id_lugar
                ).execute()

                lugares = await admin.table("places").select(
                    "id"
                ).eq("id", id_lugar).execute()

                verificar(
                    "Lugar temporal eliminado",
                    len(lugares.data) == 0
                )

                catalogo = await admin.table("places").select(
                    "id"
                ).eq("active", True).execute()

                print(
                    "Lugares activos restantes:",
                    len(catalogo.data)
                )

                verificar(
                    "Catalogo original conservado",
                    len(catalogo.data) == 21
                )

            except Exception as error:

                resultados.append(False)
                print("[ERROR] Limpieza:", error)

        for cliente in [visitante, admin]:

            if cliente:

                try:

                    await cliente.auth.sign_out({
                        "scope": "local"
                    })

                except Exception as error:

                    resultados.append(False)
                    print("[ERROR] Cierre de sesion:", error)

        print("\nIdentificador de prueba:", marca)

        print("\n" + "=" * 55)
        print("RESULTADOS")
        print("Pruebas exitosas:", sum(resultados))
        print("Pruebas ejecutadas:", len(resultados))
        print("Pruebas fallidas:", len(resultados) - sum(resultados))
        print("Pruebas esperadas: 9")
        print("=" * 55)


asyncio.run(main())

sys.exit(
    0 if len(resultados) == 9 and all(resultados)
    else 1
)
