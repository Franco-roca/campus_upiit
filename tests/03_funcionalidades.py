import sys
from uuid import uuid4
# Proyecto: Guia interactiva del campus UPIIT
# Sprint 1: Pruebas de funcionalidades y acceso

from config_local import create_client
from postgrest.exceptions import APIError

# Cargar configuracion
from config_local import (
    obtener_configuracion,
    CORREO_ADMIN,
    CORREO_VISITANTE
)

url, key, clave_local = obtener_configuracion()

resultados = []
visitante = None
admin = None
id_lugar = None
id_visitante = None
id_admin = None
limpiar_favoritos = False


def verificar(nombre, condicion):
    resultados.append(bool(condicion))

    if condicion:
        print("[CORRECTO]", nombre)
    else:
        print("[FALLO]", nombre)


def acceso_denegado(nombre, operacion):
    try:
        operacion()
        verificar(nombre, False)

    except APIError as error:
        verificar(nombre, str(error.code) == "42501")
        print("Codigo:", error.code)


def iniciar_sesion(correo):
    cliente = create_client(url, key)

    print("\nCuenta:", correo)
    password = clave_local

    respuesta = cliente.auth.sign_in_with_password({
        "email": correo,
        "password": password
    })

    if not respuesta.user or not respuesta.session:
        raise RuntimeError("Sesion no iniciada")

    return cliente, respuesta.user.id


print("=" * 55)
print("PRUEBA 03 - FUNCIONALIDADES Y ACCESO")
print("=" * 55)

try:
    visitante, id_visitante = iniciar_sesion(
        CORREO_VISITANTE
    )

    admin, id_admin = iniciar_sesion(
        CORREO_ADMIN
    )

    # Buscar un lugar que ninguna de las dos cuentas
    # tenga registrado previamente como favorito

    lugares = (
        visitante.table("places")
        .select("id, name")
        .eq("active", True)
        .execute()
        .data
    )

    favoritos_visitante = (
        visitante.table("favorites")
        .select("place_id")
        .execute()
        .data
    )

    favoritos_admin = (
        admin.table("favorites")
        .select("place_id")
        .execute()
        .data
    )

    ocupados = {
        favorito["place_id"]
        for favorito in favoritos_visitante + favoritos_admin
    }

    lugar = next(
        (l for l in lugares if l["id"] not in ocupados),
        None
    )

    if lugar is None:
        raise Exception("No hay lugares disponibles para la prueba")

    id_lugar = lugar["id"]
    limpiar_favoritos = True

    print("\nLugar seleccionado:", lugar["name"])

    print("\n--- PRUEBAS DE FAVORITOS ---")

    favorito_visitante = {
        "user_id": id_visitante,
        "place_id": id_lugar
    }

    favorito_admin = {
        "user_id": id_admin,
        "place_id": id_lugar
    }

    # Agregar favorito del visitante
    respuesta = (
        visitante.table("favorites")
        .insert(favorito_visitante)
        .execute()
    )

    verificar(
        "Visitante puede agregar favoritos",
        len(respuesta.data) == 1
    )

    # Consultar favorito propio
    respuesta = (
        visitante.table("favorites")
        .select("*")
        .eq("place_id", id_lugar)
        .execute()
    )

    verificar(
        "Visitante puede consultar sus favoritos",
        len(respuesta.data) == 1
    )

    # Intentar crear un favorito para otro usuario
    acceso_denegado(
        "Visitante no puede agregar favoritos de otro usuario",
        lambda: visitante.table("favorites")
        .insert(favorito_admin)
        .execute()
    )

    # Limpiar un posible registro inesperado
    admin.table("favorites").delete().eq(
        "user_id", id_admin
    ).eq("place_id", id_lugar).execute()

    # Agregar favorito del administrador
    respuesta = (
        admin.table("favorites")
        .insert(favorito_admin)
        .execute()
    )

    verificar(
        "Administrador puede agregar sus favoritos",
        len(respuesta.data) == 1
    )

    # Comprobar privacidad de favoritos
    respuesta = (
        visitante.table("favorites")
        .select("*")
        .eq("user_id", id_admin)
        .execute()
    )

    verificar(
        "Visitante no puede consultar favoritos ajenos",
        len(respuesta.data) == 0
    )

    respuesta = (
        admin.table("favorites")
        .select("*")
        .eq("user_id", id_visitante)
        .execute()
    )

    verificar(
        "Administrador no puede consultar favoritos ajenos",
        len(respuesta.data) == 0
    )

    # Eliminar favorito propio
    visitante.table("favorites").delete().eq(
        "user_id", id_visitante
    ).eq("place_id", id_lugar).execute()

    respuesta = (
        visitante.table("favorites")
        .select("*")
        .eq("place_id", id_lugar)
        .execute()
    )

    verificar(
        "Visitante puede eliminar sus favoritos",
        len(respuesta.data) == 0
    )

    print("\n--- PRUEBAS DE EVENTOS ---")

    eventos = (
        visitante.table("events")
        .select("*")
        .execute()
        .data
    )

    verificar(
        "Visitante puede consultar la tabla de eventos",
        isinstance(eventos, list)
    )

    print("Eventos disponibles:", len(eventos))

    verificar(
        "No aparecen eventos inactivos",
        bool(eventos)
        and all(evento["active"] for evento in eventos)
    )

    eventos_admin = (
        admin.table("events")
        .select("*")
        .execute()
        .data
    )

    verificar(
        "Administrador puede consultar la tabla de eventos",
        isinstance(eventos_admin, list)
    )

    print("\n--- PRUEBAS DE HISTORIAL ---")

    visitas = (
        visitante.table("visits")
        .select("*")
        .execute()
        .data
    )

    verificar(
        "Visitante puede consultar su historial",
        isinstance(visitas, list)
    )

    print("Visitas registradas:", len(visitas))

    visitas_admin = (
        admin.table("visits")
        .select("*")
        .execute()
        .data
    )

    verificar(
        "Administrador puede consultar visitas",
        isinstance(visitas_admin, list)
    )

    print("Visitas totales:", len(visitas_admin))

    # La escritura directa debe estar bloqueada
    # Se intenta insertar una visita ficticia local

    id_visita_prueba = str(uuid4())
    print("UUID de visita temporal:", id_visita_prueba)

    acceso_denegado(
        "Visitante no tiene permiso de insercion directa en visitas",
        lambda: visitante.table("visits")
        .insert({
            "id": id_visita_prueba,
            "user_id": id_visitante,
            "place_id": id_lugar,
            "method": "qr"
        })
        .execute()
    )

except Exception as error:
    resultados.append(False)
    print("\n[ERROR]", str(error))

finally:
    print("\n--- LIMPIEZA ---")

    if limpiar_favoritos:
        for cliente, usuario in [
            (visitante, id_visitante),
            (admin, id_admin)
        ]:
            try:
                cliente.table("favorites").delete().eq(
                    "user_id", usuario
                ).eq("place_id", id_lugar).execute()

                restantes = (
                    cliente.table("favorites")
                    .select("*")
                    .eq("user_id", usuario)
                    .eq("place_id", id_lugar)
                    .execute()
                    .data
                )

                verificar(
                    "Favoritos temporales eliminados",
                    len(restantes) == 0
                )

            except Exception as error:
                resultados.append(False)
                print("[ERROR] Limpieza:", error)

    for cliente in [visitante, admin]:
        if cliente:
            try:
                cliente.auth.sign_out({"scope": "local"})

            except Exception as error:
                resultados.append(False)
                print("[ERROR] Cierre de sesion:", error)

    print("\n" + "=" * 55)
    print("RESULTADOS")
    print("Pruebas exitosas:", sum(resultados))
    print("Pruebas ejecutadas:", len(resultados))
    print("Pruebas fallidas:", len(resultados) - sum(resultados))
    print("=" * 55)
print("Pruebas esperadas: 15")
sys.exit(0 if len(resultados) == 15 and all(resultados) else 1)
