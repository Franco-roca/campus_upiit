import re
import time
from html.parser import HTMLParser
from urllib.parse import urlparse, parse_qs

import httpx


MAILPIT = "http://127.0.0.1:55424"


class ExtractorEnlaces(HTMLParser):

    def __init__(self):
        super().__init__()
        self.enlaces = []

    def handle_starttag(self, tag, attrs):
        if tag == "a":
            for nombre, valor in attrs:
                if nombre == "href" and valor:
                    self.enlaces.append(valor)


def enlace_valido(enlace):
    partes = urlparse(enlace)
    parametros = parse_qs(partes.query)

    return (
        partes.scheme == "http"
        and partes.netloc in (
            "127.0.0.1:55421",
            "localhost:55421"
        )
        and partes.path == "/auth/v1/verify"
        and parametros.get("type") == ["recovery"]
        and bool(parametros.get("token"))
    )


def recuperar_enlace(correo, espera=30):

    if not re.fullmatch(
        r"test-recuperacion-[a-f0-9]{32}@campus\.test",
        correo
    ):
        raise ValueError("Correo temporal no autorizado")

    limite = time.monotonic() + espera

    with httpx.Client(
        trust_env=False,
        follow_redirects=False,
        timeout=5
    ) as http:

        while time.monotonic() < limite:

            respuesta = http.get(
                MAILPIT + "/api/v1/messages"
            )

            if respuesta.status_code != 200:
                raise RuntimeError("Error en Mailpit")

            mensajes = respuesta.json().get("messages") or []

            for mensaje in mensajes:

                destinatarios = {
                    persona.get("Address", "").lower()
                    for persona in mensaje.get("To", [])
                }

                if correo.lower() not in destinatarios:
                    continue

                identificador = mensaje.get("ID", "")

                if not re.fullmatch(
                    r"[A-Za-z0-9_-]+",
                    identificador
                ):
                    continue

                detalle = http.get(
                    MAILPIT + "/api/v1/message/" + identificador
                )

                if detalle.status_code != 200:
                    raise RuntimeError("Error al consultar mensaje")

                extractor = ExtractorEnlaces()

                extractor.feed(
                    detalle.json().get("HTML") or ""
                )

                for enlace in extractor.enlaces:

                    if enlace_valido(enlace):

                        verificacion = http.get(enlace)

                        if verificacion.status_code not in (
                            302, 303, 307, 308
                        ):
                            raise RuntimeError(
                                "Respuesta de recuperacion incorrecta"
                            )

                        destino = verificacion.headers.get(
                            "Location", ""
                        )

                        partes = urlparse(destino)

                        if (
                            partes.scheme != "http"
                            or partes.hostname not in (
                                "localhost", "127.0.0.1"
                            )
                            or partes.username is not None
                            or partes.password is not None
                        ):
                            raise RuntimeError(
                                "Redireccion no autorizada"
                            )

                        print(
                            "[DIAGNOSTICO] HTTP:",
                            verificacion.status_code
                        )

                        print(
                            "[DIAGNOSTICO] Host:",
                            partes.hostname
                        )

                        print(
                            "[DIAGNOSTICO] Puerto:",
                            partes.port
                        )

                        print(
                            "[DIAGNOSTICO] Ruta:",
                            partes.path
                        )

                        print(
                            "[DIAGNOSTICO] Parametros query:",
                            sorted(parse_qs(partes.query).keys())
                        )

                        print(
                            "[DIAGNOSTICO] Parametros fragmento:",
                            sorted(parse_qs(partes.fragment).keys())
                        )

                        return destino

            time.sleep(1)

    raise TimeoutError(
        "No se encontro el correo de recuperacion"
    )
