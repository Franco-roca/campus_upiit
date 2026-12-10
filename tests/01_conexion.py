# Proyecto: Guia interactiva del campus UPIIT
# Sprint 1 V2: Conexion y autenticacion local

import sys

from config_local import (
    iniciar_sesion,
    CORREO_ADMIN,
    CORREO_VISITANTE
)

resultados = []


def verificar(nombre, condicion):
    resultados.append(bool(condicion))
    print(
        "[CORRECTO]" if condicion else "[FALLO]",
        nombre
    )


def probar_usuario(correo, rol):
    cliente = None

    try:
        print("\n--- CUENTA:", correo, "---")

        cliente, id_usuario = iniciar_sesion(correo)

        verificar(
            "Conexion e inicio de sesion",
            bool(id_usuario)
        )

        perfil = (
            cliente.table("profiles")
            .select("id, name, role, active")
            .eq("id", id_usuario)
            .single()
            .execute()
            .data
        )

        verificar(
            "Perfil recuperado correctamente",
            perfil["id"] == id_usuario
        )

        verificar(
            "Rol esperado: " + rol,
            perfil["role"] == rol
        )

        verificar(
            "Usuario activo",
            perfil["active"] is True
        )

        lugares = (
            cliente.table("places")
            .select("name, zone, floor, qr_code")
            .eq("active", True)
            .order("name")
            .execute()
            .data
        )

        verificar(
            "Catalogo de 21 instalaciones",
            len(lugares) == 21
        )

        for i, lugar in enumerate(lugares, start=1):
            print(
                f"{i}. {lugar['name']} | "
                f"{lugar['zone']} | "
                f"{lugar['qr_code']}"
            )

    except Exception as error:
        resultados.append(False)
        print("[ERROR]", type(error).__name__)

    finally:
        if cliente:
            try:
                cliente.auth.sign_out({
                    "scope": "local"
                })

                verificar(
                    "Cierre de sesion",
                    cliente.auth.get_session() is None
                )

            except Exception as error:
                resultados.append(False)
                print(
                    "[ERROR] Cierre de sesion:",
                    type(error).__name__
                )


print("=" * 55)
print("PRUEBA 01 - CONEXION Y AUTENTICACION LOCAL")
print("=" * 55)

probar_usuario(CORREO_VISITANTE, "visitor")
probar_usuario(CORREO_ADMIN, "admin")

print("\n" + "=" * 55)
print("RESULTADOS")
print("Pruebas exitosas:", sum(resultados))
print("Pruebas ejecutadas:", len(resultados))
print("Pruebas fallidas:", len(resultados) - sum(resultados))
print("Pruebas esperadas: 12")
print("=" * 55)

sys.exit(
    0 if len(resultados) == 12 and all(resultados)
    else 1
)
