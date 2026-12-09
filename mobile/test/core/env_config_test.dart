import 'package:campus_upiit_mobile/core/config/env_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('modo conectado: https, o http solo en la propia máquina', () {
    bool usable(String url) => EnvConfig.isUsableBackend(url, 'clave');
    expect(usable('https://abc.supabase.co'), isTrue);
    expect(usable('http://127.0.0.1:55421'), isTrue);
    expect(usable('http://localhost:55421'), isTrue);
    expect(usable('http://[::1]:55421'), isTrue);
    expect(usable('http://192.168.1.20:55421'), isFalse);
    expect(usable('http://10.0.2.2:55421'), isFalse);
    expect(usable('http://abc.supabase.co'), isFalse);
    expect(usable('https://TU_PROYECTO.supabase.co'), isFalse);
    expect(EnvConfig.isUsableBackend('http://127.0.0.1:55421', ''), isFalse);
    expect(
      EnvConfig.isUsableBackend('https://abc.supabase.co', 'TU_CLAVE_PUBLICA'),
      isFalse,
    );
  });

  test('URL base de WebAR: producción HTTPS y desarrollo local loopback', () {
    expect(
      EnvConfig.isUsableWebArUrl('https://campus-upiit-ar.vercel.app'),
      isTrue,
    );
    expect(
      EnvConfig.isUsableWebArUrl('https://campus-upiit-ar.vercel.app/'),
      isTrue,
    );
    expect(EnvConfig.isUsableWebArUrl('http://localhost:5173'), isTrue);
    expect(EnvConfig.isUsableWebArUrl('http://127.0.0.1:5173'), isTrue);
    expect(EnvConfig.isUsableWebArUrl('http://[::1]:5173'), isTrue);

    expect(EnvConfig.isUsableWebArUrl(''), isFalse);
    expect(EnvConfig.isUsableWebArUrl('https://TU_WEBAR.example.com'), isFalse);
    expect(EnvConfig.isUsableWebArUrl('http://192.168.1.20:5173'), isFalse);
    expect(EnvConfig.isUsableWebArUrl('http://10.0.2.2:5173'), isFalse);
    expect(
      EnvConfig.isUsableWebArUrl('http://campus-upiit-ar.vercel.app'),
      isFalse,
    );
    expect(
      EnvConfig.isUsableWebArUrl('https://user:pass@campus-upiit-ar.vercel.app'),
      isFalse,
    );
    expect(
      EnvConfig.isUsableWebArUrl('https://campus-upiit-ar.vercel.app/?qr=test'),
      isFalse,
    );
    expect(
      EnvConfig.isUsableWebArUrl('https://campus-upiit-ar.vercel.app/#sec'),
      isFalse,
    );
    expect(EnvConfig.isUsableWebArUrl('javascript:alert(1)'), isFalse);
  });
}
