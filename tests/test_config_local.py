import os
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, "tests")

from config_local import (
    obtener_configuracion,
    iniciar_sesion
)


class PruebasConfiguracion(unittest.TestCase):

    def test_url_remota(self):
        with patch.dict(os.environ, {
            "CAMPUS_LOCAL_URL": "https://example.com"
        }, clear=True):
            with self.assertRaises(RuntimeError):
                obtener_configuracion()

    def test_puerto_incorrecto(self):
        with patch.dict(os.environ, {
            "CAMPUS_LOCAL_URL": "http://127.0.0.1:54321"
        }, clear=True):
            with self.assertRaises(RuntimeError):
                obtener_configuracion()

    def test_clave_api_ausente(self):
        with patch.dict(os.environ, {}, clear=True):
            with self.assertRaises(RuntimeError):
                obtener_configuracion()

    def test_contrasena_invalida(self):
        with patch.dict(os.environ, {
            "CAMPUS_LOCAL_ANON_KEY": "clave-ficticia",
            "CAMPUS_DEMO_CLAVE": "123"
        }, clear=True):
            with self.assertRaises(RuntimeError):
                obtener_configuracion()

    def test_configuracion_local_valida(self):
        with patch.dict(os.environ, {
            "CAMPUS_LOCAL_ANON_KEY": "clave-ficticia",
            "CAMPUS_DEMO_CLAVE": "contrasena-ficticia-123"
        }, clear=True):
            url, key, password = obtener_configuracion()

            self.assertEqual(
                url, "http://127.0.0.1:55421"
            )

            self.assertEqual(key, "clave-ficticia")

    def test_usuario_no_autorizado(self):
        with self.assertRaises(ValueError):
            iniciar_sesion("usuario@example.com")



    def test_eliminar_proxies(self):
        from config_local import aislar_conexiones

        variables = {
            "HTTP_PROXY": "http://proxy.example:8080",
            "https_proxy": "http://proxy.example:8080",
            "ALL_PROXY": "http://proxy.example:8080",
            "wss_proxy": "http://proxy.example:8080"
        }

        with patch.dict(os.environ, variables, clear=True):
            aislar_conexiones()

            for nombre in variables:
                self.assertNotIn(nombre, os.environ)

            self.assertEqual(
                os.environ["NO_PROXY"],
                "127.0.0.1,localhost,::1"
            )

    def test_conservar_configuracion(self):
        from config_local import aislar_conexiones

        with patch.dict(os.environ, {
            "CAMPUS_LOCAL_URL": "http://127.0.0.1:55421",
            "CAMPUS_LOCAL_ANON_KEY": "clave-ficticia",
            "CAMPUS_DEMO_CLAVE": "contrasena-ficticia-123"
        }, clear=True):
            aislar_conexiones()

            self.assertEqual(
                os.environ["CAMPUS_LOCAL_ANON_KEY"],
                "clave-ficticia"
            )

            self.assertEqual(
                os.environ["CAMPUS_DEMO_CLAVE"],
                "contrasena-ficticia-123"
            )


if __name__ == "__main__":
    unittest.main(verbosity=2)
