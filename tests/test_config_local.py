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


if __name__ == "__main__":
    unittest.main(verbosity=2)
