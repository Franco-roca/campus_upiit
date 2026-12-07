import 'dart:typed_data';

/// Validadores estrictos de entrada y de archivos binarios alineados con las
/// restricciones de PostgreSQL (`001_schema.sql`, `006_places_location.sql`)
/// y Supabase Storage (`docs/integracion.md` sección 11).
class CampusValidators {
  CampusValidators._();

  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );

  static final RegExp _qrSlugRegex = RegExp(
    r'^[a-z0-9]+(?:-[a-z0-9]+)*$',
  );

  static final RegExp _totpCodeRegex = RegExp(r'^\d{6}$');

  static String? validateEmail(String? value) {
    final clean = (value ?? '').trim();
    if (clean.isEmpty) {
      return 'Ingresa tu correo electrónico.';
    }
    if (!_emailRegex.hasMatch(clean)) {
      return 'Ingresa un correo electrónico con formato válido.';
    }
    return null;
  }

  static String? validateLoginPassword(String? value) {
    if ((value ?? '').isEmpty) {
      return 'Ingresa tu contraseña.';
    }
    return null;
  }

  /// Valida contraseña robusta para creación o actualización de credenciales.
  static String? validateStrongPassword(String? value) {
    final password = value ?? '';
    if (password.length < 8) {
      return 'La contraseña debe tener al menos 8 caracteres.';
    }
    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      return 'Incluye al menos una letra mayúscula.';
    }
    if (!RegExp(r'[a-z]').hasMatch(password)) {
      return 'Incluye al menos una letra minúscula.';
    }
    if (!RegExp(r'[0-9]').hasMatch(password)) {
      return 'Incluye al menos un número.';
    }
    return null;
  }

  /// Evalúa la fortaleza de la contraseña en una escala de 0 a 4.
  static int passwordStrengthScore(String password) {
    if (password.isEmpty) return 0;
    var score = 0;
    if (password.length >= 8) score++;
    if (RegExp(r'[A-Z]').hasMatch(password) &&
        RegExp(r'[a-z]').hasMatch(password)) {
      score++;
    }
    if (RegExp(r'[0-9]').hasMatch(password)) score++;
    if (RegExp(r'[!@#$%^&*(),.?":{}|<>_\-+=]').hasMatch(password) ||
        password.length >= 12) {
      score++;
    }
    return score;
  }

  static String? validateTotpCode(String? value) {
    final clean = (value ?? '').trim().replaceAll(' ', '');
    if (clean.isEmpty) {
      return 'Ingresa el código de 6 dígitos.';
    }
    if (!_totpCodeRegex.hasMatch(clean)) {
      return 'El código debe contener exactamente 6 dígitos numéricos.';
    }
    return null;
  }

  static String? validateRequiredText(
    String? value, {
    required String fieldName,
    int minLength = 2,
    int maxLength = 200,
  }) {
    final clean = (value ?? '').trim();
    if (clean.isEmpty) {
      return 'El campo $fieldName es obligatorio.';
    }
    if (clean.length < minLength) {
      return '$fieldName debe tener al menos $minLength caracteres.';
    }
    if (clean.length > maxLength) {
      return '$fieldName no puede superar $maxLength caracteres.';
    }
    return null;
  }

  static String? validateQrCode(String? value) {
    final clean = (value ?? '').trim().toLowerCase();
    if (clean.isEmpty) {
      return 'El identificador QR es obligatorio.';
    }
    if (clean.length < 3 || clean.length > 80) {
      return 'El código QR debe medir entre 3 y 80 caracteres.';
    }
    if (!_qrSlugRegex.hasMatch(clean)) {
      return 'Usa solo minúsculas, números y guiones medios (ej. lab-computo-1).';
    }
    return null;
  }

  /// Convierte un nombre legible en un slug seguro para código QR.
  static String suggestQrSlug(String name) {
    const replacements = <String, String>{
      'á': 'a',
      'é': 'e',
      'í': 'i',
      'ó': 'o',
      'ú': 'u',
      'ü': 'u',
      'ñ': 'n',
    };
    var text = name.trim().toLowerCase();
    replacements.forEach((k, v) {
      text = text.replaceAll(k, v);
    });
    text = text.replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    text = text.replaceAll(RegExp(r'^-+|-+$'), '');
    return text;
  }

  static String? validateDoubleRange(
    String? value, {
    required String fieldName,
    required double min,
    required double max,
  }) {
    final clean = (value ?? '').trim();
    if (clean.isEmpty) return null; // Campos opcionales permitidos en NULL
    final parsed = double.tryParse(clean);
    if (parsed == null) {
      return '$fieldName debe ser un número válido.';
    }
    if (parsed < min || parsed > max) {
      return '$fieldName debe estar entre $min y $max.';
    }
    return null;
  }

  static String? validateHttpUrl(String? value) {
    final clean = (value ?? '').trim();
    if (clean.isEmpty) return null;
    final uri = Uri.tryParse(clean);
    if (uri == null ||
        !(uri.scheme == 'https' || uri.scheme == 'http') ||
        uri.host.isEmpty) {
      return 'Ingresa una URL válida (https://...).';
    }
    return null;
  }

  static const int maxImageBytes = 5 * 1024 * 1024; // 5 MB
  static const int maxModelBytes = 20 * 1024 * 1024; // 20 MB

  /// Valida extensión, tamaño (<= 5 MB) y cabecera binaria (magic bytes) de imagen.
  static String? validateImageFile({
    required String fileName,
    required Uint8List bytes,
  }) {
    final lower = fileName.toLowerCase();
    final validExt =
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.webp');
    if (!validExt) {
      return 'Formato no permitido. Usa únicamente .jpg, .png o .webp.';
    }
    if (bytes.isEmpty) {
      return 'El archivo de imagen está vacío.';
    }
    if (bytes.lengthInBytes > maxImageBytes) {
      return 'La imagen supera el límite permitido de 5 MB.';
    }

    // Validación de magic bytes para evitar archivos falsificados por extensión.
    final isJpeg =
        bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF;
    final isPng =
        bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47;
    final isWebp =
        bytes.length >= 12 &&
        bytes[0] == 0x52 && // R
        bytes[1] == 0x49 && // I
        bytes[2] == 0x46 && // F
        bytes[3] == 0x46 && // F
        bytes[8] == 0x57 && // W
        bytes[9] == 0x45 && // E
        bytes[10] == 0x42 && // B
        bytes[11] == 0x50; // P

    if (!isJpeg && !isPng && !isWebp) {
      return 'El contenido del archivo no corresponde a una imagen JPEG, PNG o WebP válida.';
    }
    return null;
  }

  static String detectImageContentType(String fileName, Uint8List bytes) {
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45) {
      return 'image/webp';
    }
    if (fileName.toLowerCase().endsWith('.png')) return 'image/png';
    if (fileName.toLowerCase().endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  static String extensionForImageMime(String mime) {
    return switch (mime) {
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => 'jpg',
    };
  }

  /// Valida extensión `.glb`, tamaño (<= 20 MB) y cabecera binaria `glTF` (`0x676C5446`).
  static String? validateGlbFile({
    required String fileName,
    required Uint8List bytes,
  }) {
    if (!fileName.toLowerCase().endsWith('.glb')) {
      return 'El modelo 3D debe tener extensión .glb.';
    }
    if (bytes.lengthInBytes < 12) {
      return 'El archivo .glb es demasiado pequeño o está corrupto.';
    }
    if (bytes.lengthInBytes > maxModelBytes) {
      return 'El modelo 3D supera el límite permitido de 20 MB.';
    }

    // Cabecera mágica estándar de glTF binario: 'g' 'l' 'T' 'F'
    final isGlbHeader =
        bytes[0] == 0x67 &&
        bytes[1] == 0x6C &&
        bytes[2] == 0x54 &&
        bytes[3] == 0x46;

    if (!isGlbHeader) {
      return 'El archivo no tiene una cabecera binaria glTF (.glb) válida.';
    }
    return null;
  }
}
