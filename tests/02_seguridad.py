import sys
# Proyecto: Guia interactiva del campus UPIIT
# Sprint 1: Pruebas de seguridad y permisos

from uuid import uuid4
from config_local import create_client
from postgrest.exceptions import APIError

# Configuracion de Supabase
from config_local import (
    obtener_configuracion,
    CORREO_ADMIN,
    CORREO_VISITANTE
)

url, key, clave_local = obtener_configuracion()

resultados = []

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
print("PRUEBA 02 - SEGURIDAD Y PERMISOS")
print("=" * 55)

# Crear un identificador unico para los registros de prueba
qr_prueba = "test-seguridad-" + uuid4().hex

visitante = None
admin = None

try:
    # Iniciar las dos sesiones independientes
    visitante, id_visitante = iniciar_sesion(
        CORREO_VISITANTE
    )

    admin, id_admin = iniciar_sesion(
        CORREO_ADMIN
    )

    # Obtener una categoria valida del catalogo
    ejemplo = (
        admin.table("places")
        .select("category, zone, floor, building")
        .limit(1)
        .execute()
        .data[0]
    )

    lugar_prueba = {
        "name": "Lugar temporal de prueba",
        "description": "Registro para pruebas de seguridad",
        "category": ejemplo["category"],
        "zone": ejemplo["zone"],
        "floor": ejemplo["floor"],
        "building": ejemplo["building"],
        "qr_code": qr_prueba,
        "active": True
    }

    print("\n--- PRUEBAS DEL VISITANTE ---")

    # Consultar perfiles visibles
    perfiles = (
        visitante.table("profiles")
        .select("id, role")
        .execute()
        .data
    )

    verificar(
        "Visitante consulta solamente su perfil",
        len(perfiles) == 1
        and perfiles[0]["id"] == id_visitante
    )

    # Intentar consultar el perfil del administrador
    perfil_admin = (
        visitante.table("profiles")
        .select("id")
        .eq("id", id_admin)
        .execute()
        .data
    )

    verificar(
        "Visitante no puede consultar al administrador",
        len(perfil_admin) == 0
    )

    # Comprobar que el visitante no puede escribir su rol
    acceso_denegado(
        "Visitante no puede modificar su rol",
        lambda: visitante.table("profiles")
        .update({"role": "visitor"})
        .eq("id", id_visitante)
        .execute()
    )

    # Intentar crear un lugar
    acceso_denegado(
        "Visitante no puede crear lugares",
        lambda: visitante.table("places")
        .insert(lugar_prueba)
        .execute()
    )

    print("\n--- PRUEBAS DEL ADMINISTRADOR ---")

    perfiles = (
        admin.table("profiles")
        .select("id, role")
        .execute()
        .data
    )

    ids = {perfil["id"] for perfil in perfiles}

    verificar(
        "Administrador puede consultar ambos perfiles",
        id_visitante in ids and id_admin in ids
    )

    # Limpiar si el intento del visitante tuvo exito
    admin.table("places").delete().eq(
        "qr_code", qr_prueba
    ).execute()

    # Crear un lugar temporal
    nuevo_lugar = (
        admin.table("places")
        .insert(lugar_prueba)
        .execute()
        .data
    )

    verificar(
        "Administrador puede crear lugares",
        len(nuevo_lugar) == 1
    )

    # Modificar el lugar temporal
    lugar_modificado = (
        admin.table("places")
        .update({"name": "Lugar temporal actualizado"})
        .eq("qr_code", qr_prueba)
        .execute()
        .data
    )

    verificar(
        "Administrador puede actualizar lugares",
        len(lugar_modificado) == 1
        and lugar_modificado[0]["name"]
        == "Lugar temporal actualizado"
    )

    # Comprobar la restriccion de escritura directa del rol
    acceso_denegado(
        "Administrador no puede modificar directamente su rol",
        lambda: admin.table("profiles")
        .update({"role": "admin"})
        .eq("id", id_admin)
        .execute()
    )

except Exception as error:
    resultados.append(False)
    print("\n[ERROR]", str(error))

finally:
    print("\n--- LIMPIEZA ---")

    if admin:
        try:
            admin.table("places").delete().eq(
                "qr_code", qr_prueba
            ).execute()

            restantes = (
                admin.table("places")
                .select("id")
                .eq("qr_code", qr_prueba)
                .execute()
                .data
            )

            verificar(
                "Registro temporal eliminado",
                len(restantes) == 0
            )

        except Exception as error:
            resultados.append(False)
            print("[ERROR] Limpieza:", error)
            print("QR temporal:", qr_prueba)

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
print("Pruebas esperadas: 9")
sys.exit(0 if len(resultados) == 9 and all(resultados) else 1)
