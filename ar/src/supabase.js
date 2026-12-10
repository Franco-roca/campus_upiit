
import { createClient } from '@supabase/supabase-js';

// Obtener variables de entorno
const url = import.meta.env.VITE_SUPABASE_URL;

const key =
    import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY ||
    import.meta.env.VITE_SUPABASE_ANON_KEY;

let supabase = null;
let supabaseConfigError = null;

// Comprobar si una dirección corresponde a loopback
function isLoopback(hostname) {

    const host = hostname.toLowerCase();

    return [
        'localhost',
        '127.0.0.1',
        '[::1]',
        '::1'
    ].includes(host);
}

// Validar URL de Supabase
function validSupabaseUrl(value) {

    if (
        typeof value !== 'string' ||
        !value.trim()
    ) {
        return false;
    }

    try {

        const parsed = new URL(value);

        // No permitir credenciales, parámetros ni fragmentos
        if (
            parsed.username ||
            parsed.password ||
            parsed.search ||
            parsed.hash
        ) {
            return false;
        }

        // La URL base debe apuntar a la raíz
        if (parsed.pathname !== '/') {
            return false;
        }

        // HTTPS permitido en servidores externos
        if (parsed.protocol === 'https:') {
            return true;
        }

        // HTTP permitido exclusivamente en loopback
        if (
            parsed.protocol === 'http:' &&
            isLoopback(parsed.hostname)
        ) {
            return true;
        }

        return false;

    } catch {

        return false;

    }
}

// Aceptar únicamente claves públicas de cliente
function validClientKey(value) {

    if (typeof value !== 'string' || !value) {
        return false;
    }

    // Clave pública actual de Supabase
    if (value.startsWith('sb_publishable_')) {
        return value.length > 'sb_publishable_'.length;
    }

    // Compatibilidad con claves anon JWT anteriores
    try {

        const parts = value.split('.');

        if (parts.length !== 3) return false;

        let payload = parts[1]
            .replace(/-/g, '+')
            .replace(/_/g, '/');

        payload += '='.repeat(
            (4 - payload.length % 4) % 4
        );

        const decoded = JSON.parse(atob(payload));

        return decoded.role === 'anon';

    } catch {

        return false;

    }
}

// Comprobar configuración
if (!url) {

    supabaseConfigError =
        'No se encontró la URL de Supabase.';

} else if (!validSupabaseUrl(url)) {

    supabaseConfigError =
        'La URL de Supabase no es válida o utiliza un protocolo no permitido.';

} else if (!key) {

    supabaseConfigError =
        'No se encontró la clave pública de Supabase.';

} else if (!validClientKey(key)) {

    supabaseConfigError =
        'La clave de Supabase no es válida.';

} else {

    try {

        supabase = createClient(url, key, {
            auth: {
                persistSession: true,
                autoRefreshToken: true,
                detectSessionInUrl: true
            }
        });

    } catch (error) {

        console.error(
            'Error de configuración:',
            error.message
        );

        supabaseConfigError =
            'No se pudo inicializar Supabase.';

    }

}

// Exportar cliente y error de configuración
export { supabase, supabaseConfigError };
