# Proyecto: Guia interactiva del campus UPIIT
# Sprint 1 V2: Pruebas de RPC administrativas

import sys
from uuid import uuid4
from secrets import token_hex
from postgrest.exceptions import APIError

from config_local import (
    crear_cliente,
    iniciar_sesion,
    CORREO_ADMIN,
    CORREO_VISITANTE
)

resultados = []
admin = None
visitante = None
temporal = None
id_temporal = None


def verificar(nombre, condicion):
    resultados.append(bool(condicion))
    print("[CORRECTO]" if condicion else "[FALLO]", nombre)


def esperar_error(nombre, codigo, operacion):
    try:
        operacion()
        verificar(nombre, False)
    except APIError as error:
        verificar(nombre, str(error.code) == codigo)


def actualizar(cliente, identificador, **cambios):
    return cliente.rpc("admin_update_user", {
        "p_user_id": identificador,
        **cambios
    }).execute()


def perfil(identificador):
    return (
        admin.table("profiles")
        .select("id, role, active")
        .eq("id", identificador)
        .single()
        .execute()
        .data
    )


try:
    admin, id_admin = iniciar_sesion(CORREO_ADMIN)
    visitante, id_visitante = iniciar_sesion(CORREO_VISITANTE)

    anonimo = crear_cliente()
    temporal = crear_cliente()

    correo = "test-rpc-" + uuid4().hex + "@campus.test"
    print("Cuenta temporal:", correo)

    registro = temporal.auth.sign_up({
        "email": correo,
        "password": token_hex(24),
        "options": {
            "data": {"name": "Usuario temporal RPC"}
        }
    })

    if registro.user:
        id_temporal = registro.user.id

    if not registro.user or not registro.session:
        raise RuntimeError("Registro temporal incompleto")

    usuarios = admin.rpc("admin_list_users").execute().data

    verificar(
        "Administrador puede listar usuarios",
        {id_admin, id_visitante, id_temporal}
        .issubset({u["id"] for u in usuarios})
    )

    verificar(
        "Administrador consulta el correo del usuario temporal",
        any(
            u["id"] == id_temporal and u["email"] == correo
            for u in usuarios
        )
    )

    esperar_error(
        "Visitante no puede listar usuarios",
        "42501",
        lambda: visitante.rpc("admin_list_users").execute()
    )

    esperar_error(
        "Anonimo no puede listar usuarios",
        "42501",
        lambda: anonimo.rpc("admin_list_users").execute()
    )

    esperar_error(
        "Visitante no puede modificar usuarios",
        "42501",
        lambda: actualizar(
            visitante, id_temporal, p_role="admin"
        )
    )

    esperar_error(
        "Anonimo no puede modificar usuarios",
        "42501",
        lambda: actualizar(
            anonimo, id_temporal, p_role="admin"
        )
    )

    esperar_error(
        "Administrador no puede modificarse a si mismo",
        "P0001",
        lambda: actualizar(admin, id_admin, p_active=False)
    )

    esperar_error(
        "RPC rechaza roles invalidos",
        "P0001",
        lambda: actualizar(admin, id_temporal, p_role="invalido")
    )

    esperar_error(
        "RPC rechaza solicitudes sin cambios",
        "P0001",
        lambda: actualizar(admin, id_temporal)
    )

    esperar_error(
        "RPC rechaza usuarios inexistentes",
        "P0001",
        lambda: actualizar(admin, str(uuid4()), p_active=False)
    )

    actualizar(admin, id_temporal, p_role="admin")

    verificar(
        "Administrador puede cambiar el rol de otro usuario",
        perfil(id_temporal)["role"] == "admin"
    )

    actualizar(admin, id_temporal, p_active=False)

    verificar(
        "Administrador puede desactivar otro usuario",
        perfil(id_temporal)["active"] is False
    )

    esperar_error(
        "Administrador inactivo no puede listar usuarios",
        "42501",
        lambda: temporal.rpc("admin_list_users").execute()
    )

    esperar_error(
        "Administrador inactivo no puede modificar usuarios",
        "42501",
        lambda: actualizar(
            temporal, str(uuid4()), p_role="admin"
        )
    )

    actualizar(
        admin, id_temporal,
        p_active=True, p_role="visitor"
    )

    estado = perfil(id_temporal)

    verificar(
        "Administrador puede reactivar y restaurar el rol",
        estado["active"] is True
        and estado["role"] == "visitor"
    )

except Exception as error:
    resultados.append(False)
    print("[ERROR]", type(error).__name__)

finally:
    if admin and id_temporal:
        try:
            actualizar(
                admin, id_temporal,
                p_active=False, p_role="visitor"
            )
        except Exception as error:
            resultados.append(False)
            print("[ERROR] Limpieza:", type(error).__name__)

    for cliente in (temporal, visitante, admin):
        if cliente:
            try:
                cliente.auth.sign_out({"scope": "local"})
            except Exception as error:
                resultados.append(False)
                print("[ERROR] Sesion:", type(error).__name__)

    print("=" * 55)
    print("RESULTADOS")
    print("Pruebas exitosas:", sum(resultados))
    print("Pruebas ejecutadas:", len(resultados))
    print("Pruebas fallidas:", len(resultados) - sum(resultados))
    print("Pruebas esperadas: 15")
    print("=" * 55)

sys.exit(
    0 if len(resultados) == 15 and all(resultados)
    else 1
)
