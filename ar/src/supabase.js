import { createClient } from '@supabase/supabase-js';

// Obtener variables de entorno
const url = import.meta.env.VITE_SUPABASE_URL;
const key = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY;

let supabase = null;

// Comprobar la configuracion
if (url && key?.startsWith('sb_publishable_')) {
    try {
        supabase = createClient(url, key, {
            auth: {
                persistSession: false
            }
        });
    } catch (error) {
        console.error('Error de configuracion:', error.message);
    }
}

export { supabase };