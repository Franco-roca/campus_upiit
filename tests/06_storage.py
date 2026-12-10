
# Proyecto: Guia interactiva del campus UPIIT
# Sprint 1: Pruebas de almacenamiento

import sys
import json
import struct
import zlib
from uuid import uuid4

import httpx
from config_local import create_client
from storage3.exceptions import StorageApiError

from config_local import (
    obtener_configuracion,
    CORREO_ADMIN,
    CORREO_VISITANTE
)

url, key, clave_local = obtener_configuracion()

resultados = []
archivos = []

visitante = None
admin = None

carpeta = "test-storage-" + uuid4().hex


def verificar(nombre, condicion):
    resultados.append(bool(condicion))

    if condicion:
        print("[CORRECTO]", nombre)
    else:
        print("[FALLO]", nombre)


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

    return cliente


# Generar una imagen PNG de un pixel

def crear_png(color):
    def bloque(tipo, contenido):
        return (
            struct.pack(">I", len(contenido))
            + tipo
            + contenido
            + struct.pack(
                ">I",
                zlib.crc32(tipo + contenido) & 0xffffffff
            )
        )

    cabecera = struct.pack(
        ">IIBBBBB",
        1, 1, 8, 2, 0, 0, 0
    )

    pixeles = zlib.compress(
        b"\x00" + bytes(color)
    )

    return (
        b"\x89PNG\r\n\x1a\n"
        + bloque(b"IHDR", cabecera)
        + bloque(b"IDAT", pixeles)
        + bloque(b"IEND", b"")
    )


# Generar un archivo GLB minimo valido

def crear_glb(nombre):
    modelo = {
        "asset": {"version": "2.0"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"name": nombre}]
    }

    contenido = json.dumps(modelo).encode("utf-8")
    contenido += b" " * ((-len(contenido)) % 4)

    longitud = 12 + 8 + len(contenido)

    return (
        struct.pack("<4sII", b"glTF", 2, longitud)
        + struct.pack("<I4s", len(contenido), b"JSON")
        + contenido
    )


def existe(bucket, nombre):
    objetos = bucket.list(carpeta)

    return any(
        objeto["name"] == nombre
        for objeto in objetos
    )


def esperar_denegacion(nombre, operacion):
    try:
        operacion()
        verificar(nombre, False)

    except StorageApiError as error:
        mensaje = str(error).lower()

        denegado = any(
            texto in mensaje
            for texto in [
                "403",
                "401",
                "row-level security",
                "unauthorized",
                "permission denied",
                "access denied",
                "not authorized"
            ]
        )

        verificar(nombre, denegado)
        print("Respuesta:", error)


print("=" * 55)
print("PRUEBA 06 - STORAGE")
print("=" * 55)

try:
    visitante = iniciar_sesion(
        CORREO_VISITANTE
    )

    admin = iniciar_sesion(
        CORREO_ADMIN
    )

    casos = [
        (
            "place-images",
            "prueba.png",
            "image/png",
            crear_png((255, 0, 0)),
            crear_png((0, 255, 0))
        ),
        (
            "place-models",
            "prueba.glb",
            "model/gltf-binary",
            crear_glb("Modelo inicial"),
            crear_glb("Modelo actualizado")
        )
    ]

    for bucket, nombre, mime, original, nuevo in casos:

        print("\n--- BUCKET:", bucket, "---")

        storage_admin = admin.storage.from_(bucket)
        storage_visitante = visitante.storage.from_(bucket)

        ruta = carpeta + "/" + nombre
        ruta_no_permitida = carpeta + "/visitante-" + nombre

        archivos.append(
            (bucket, ruta, ruta_no_permitida)
        )

        opciones = {
            "content-type": mime,
            "upsert": "false"
        }

        # Administrador sube un archivo

        storage_admin.upload(
            path=ruta,
            file=original,
            file_options=opciones
        )

        verificar(
            "Administrador puede subir archivos",
            existe(storage_admin, nombre)
        )

        # Visitante consulta los archivos

        verificar(
            "Visitante puede listar archivos",
            existe(storage_visitante, nombre)
        )

        descarga = storage_visitante.download(ruta)

        verificar(
            "Visitante puede descargar archivos",
            descarga == original
        )

        # Verificar URL publica sin autenticacion

        url_publica = storage_admin.get_public_url(ruta)

        partes = httpx.URL(url_publica)

        if (
            partes.scheme != "http"
            or partes.host != "127.0.0.1"
            or partes.port != 55421
            or partes.userinfo
            or not partes.path.startswith(
                "/storage/v1/object/public/"
            )
        ):
            raise RuntimeError(
                "URL publica fuera del entorno autorizado"
            )

        respuesta = httpx.get(
            url_publica,
            timeout=30,
            trust_env=False,
            follow_redirects=False
        )

        verificar(
            "URL publica funciona sin iniciar sesion",
            respuesta.status_code == 200
            and respuesta.content == original
        )

        # Visitante intenta subir un archivo

        esperar_denegacion(
            "Visitante no puede subir archivos",
            lambda: storage_visitante.upload(
                path=ruta_no_permitida,
                file=original,
                file_options=opciones
            )
        )

        # Visitante intenta actualizar un archivo

        esperar_denegacion(
            "Visitante no puede actualizar archivos",
            lambda: storage_visitante.update(
                path=ruta,
                file=nuevo,
                file_options={"content-type": mime}
            )
        )

        # Visitante intenta eliminar un archivo

        try:
            storage_visitante.remove([ruta])

        except StorageApiError as error:
            print("Respuesta de eliminacion:", error)

        verificar(
            "Visitante no puede eliminar archivos",
            existe(storage_admin, nombre)
        )

        # Administrador actualiza el archivo

        storage_admin.update(
            path=ruta,
            file=nuevo,
            file_options={"content-type": mime}
        )

        descarga = storage_admin.download(ruta)

        verificar(
            "Administrador puede actualizar archivos",
            descarga == nuevo
        )

        # Administrador elimina el archivo

        storage_admin.remove([ruta])

        verificar(
            "Administrador puede eliminar archivos",
            not existe(storage_admin, nombre)
        )

except Exception as error:
    resultados.append(False)
    print("\n[ERROR]", str(error))

finally:
    print("\n--- LIMPIEZA ---")

    if admin:
        for bucket, ruta, ruta_no_permitida in archivos:

            try:
                storage = admin.storage.from_(bucket)

                storage.remove([
                    ruta,
                    ruta_no_permitida
                ])

                restantes = storage.list(carpeta)

                verificar(
                    "Archivos temporales eliminados de " + bucket,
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

    print("\nCarpeta temporal:", carpeta)

    print("\n" + "=" * 55)
    print("RESULTADOS")
    print("Pruebas exitosas:", sum(resultados))
    print("Pruebas ejecutadas:", len(resultados))
    print("Pruebas fallidas:", len(resultados) - sum(resultados))
    print("Pruebas esperadas: 20")
    print("=" * 55)

sys.exit(0 if len(resultados) == 20 and all(resultados) else 1)
