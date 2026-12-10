
# Proyecto: Guia interactiva del campus UPIIT
# Sprint 1: Recuperacion de contrasena

import sys
from correo_local import recuperar_enlace
from urllib.parse import urlparse, parse_qs


from uuid import uuid4
from secrets import token_hex

from config_local import crear_cliente

cliente = crear_cliente()
resultados = []


def verificar(nombre, condicion):
    resultados.append(bool(condicion))

    if condicion:
        print("[CORRECTO]", nombre)
    else:
        print("[FALLO]", nombre)


print("=" * 55)
print("PRUEBA 08 - RECUPERACION DE CONTRASENA")
print("=" * 55)

try:
    correo = "test-recuperacion-" + uuid4().hex + "@campus.test"
    print("Cuenta ficticia:", correo, flush=True)
    clave_inicial = token_hex(24)

    registro = cliente.auth.sign_up({
        "email": correo,
        "password": clave_inicial,
        "options": {
            "data": {
                "name": "Usuario temporal recuperacion"
            }
        }
    })

    if not registro.user or not registro.session:
        raise RuntimeError("Registro local incompleto")

    cliente.auth.sign_out({"scope": "local"})


    # Solicitar correo de recuperacion

    cliente.auth.reset_password_for_email(correo)

    verificar(
        "Solicitud de recuperacion aceptada",
        True
    )

    enlace = recuperar_enlace(correo)

    partes = urlparse(enlace)

    if (
        partes.scheme != "http"
        or partes.hostname not in ("localhost", "127.0.0.1")
    ):
        raise RuntimeError("Enlace de recuperacion no local")

    # Validar el destino local de recuperacion
    if (
        partes.netloc not in (
            "127.0.0.1:3000",
            "localhost:3000"
        )
        or partes.path not in ("", "/")
    ):
        raise RuntimeError(
            "Destino de recuperacion no autorizado"
        )

    parametros = parse_qs(partes.query)
    codigos = parametros.get("code", [])

    if len(codigos) != 1 or not codigos[0]:
        raise RuntimeError(
            "Codigo de autorizacion ausente o invalido"
        )

    verificar(
        "Enlace de recuperacion recibido",
        True
    )

    # Intercambiar el codigo PKCE por una sesion
    respuesta = cliente.auth.exchange_code_for_session({
        "auth_code": codigos[0]
    })

    if (
        not respuesta.user
        or not respuesta.session
        or respuesta.user.email.lower() != correo.lower()
    ):
        raise Exception("Sesion de recuperacion incorrecta")

    verificar(
        "Sesion de recuperacion establecida",
        True
    )

    # Solicitar nueva contrasena

    nueva = token_hex(24)

    cliente.auth.update_user({
        "password": nueva
    })

    verificar(
        "Contrasena actualizada correctamente",
        True
    )

    cliente.auth.sign_out({"scope": "local"})

    # Verificar inicio de sesion con la nueva contrasena

    respuesta = cliente.auth.sign_in_with_password({
        "email": correo,
        "password": nueva
    })

    verificar(
        "Inicio de sesion con la nueva contrasena",
        respuesta.session is not None
    )

    cliente.auth.sign_out({"scope": "local"})

    verificar(
        "Cierre de sesion",
        cliente.auth.get_session() is None
    )

except Exception as error:
    resultados.append(False)
    print("\n[ERROR]", type(error).__name__)
    print("Codigo:", getattr(error, "code", "No disponible"))
    print("Estado HTTP:", getattr(error, "status", "No disponible"))

    print("No compartas enlaces ni tokens de recuperacion.")

finally:
    if cliente.auth.get_session():
        cliente.auth.sign_out({"scope": "local"})

    print("\n" + "=" * 55)
    print("RESULTADOS")
    print("Pruebas exitosas:", sum(resultados))
    print("Pruebas ejecutadas:", len(resultados))
    print("Pruebas fallidas:", len(resultados) - sum(resultados))
    print("Pruebas esperadas: 6")
    print("=" * 55)

sys.exit(
    0 if len(resultados) == 6 and all(resultados)
    else 1
)
