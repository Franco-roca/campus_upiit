// Validar si una direccion corresponde a loopback
function isLoopback(hostname) {

    const host = hostname.toLowerCase();

    return [
        'localhost',
        '127.0.0.1',
        '[::1]',
        '::1'
    ].includes(host);
}

// Validar direcciones de Supabase Storage
export function validStorageUrl(value, configuredUrl) {

    if (
        typeof value !== 'string' ||
        !value.trim() ||
        typeof configuredUrl !== 'string' ||
        !configuredUrl.trim()
    ) {
        return null;
    }

    let storageOrigin;

    try {

        storageOrigin = new URL(configuredUrl).origin;

    } catch {

        return null;

    }

    try {

        const url = new URL(value);

        // Solo permitir HTTP o HTTPS
        if (
            url.protocol !== 'https:' &&
            url.protocol !== 'http:'
        ) {
            return null;
        }

        // HTTP exclusivamente en loopback
        if (
            url.protocol === 'http:' &&
            !isLoopback(url.hostname)
        ) {
            return null;
        }

        // Rechazar credenciales y fragmentos
        if (
            url.username ||
            url.password ||
            url.hash
        ) {
            return null;
        }

        // Comprobar que pertenece al proyecto configurado
        if (url.origin !== storageOrigin) {
            return null;
        }

        // Permitir exclusivamente objetos de Storage
        if (
            !url.pathname.startsWith(
                '/storage/v1/object/'
            )
        ) {
            return null;
        }

        return url.href;

    } catch {

        return null;

    }
}