
import { supabase, supabaseConfigError } from './supabase.js';
import { initPlaces, resetPlaces } from './places.js';

// Elementos de la interfaz
const form = document.querySelector('#login-form');
const loginButton = document.querySelector('#login-button');
const logoutButton = document.querySelector('#logout-button');

const status = document.querySelector('#auth-status');
const userInfo = document.querySelector('#user-info');

const emailInput = document.querySelector('#email');
const passwordInput = document.querySelector('#password');

// Control de sesiones y consultas
let authRequestId = 0;
let authenticatedUserId = null;
let authenticated = false;
let validatingSession = false;

// Mostrar mensajes
function showStatus(message, success = false) {

    status.textContent = message;

    status.style.color = success
        ? '#218838'
        : '#dc3545';
}

// Limpiar la interfaz
function resetInterface(message, success = false) {

    authenticated = false;
    authenticatedUserId = null;
    validatingSession = false;

    form.hidden = false;

    logoutButton.hidden = true;
    logoutButton.disabled = false;

    userInfo.hidden = true;

    form.reset();

    passwordInput.value = '';

    loginButton.disabled = !supabase;

    resetPlaces();

    if (message) {
        showStatus(message, success);
    }
}

// Cerrar la sesión local cuando existe un problema
async function forceLocalSignOut(message) {

    try {

        await supabase.auth.signOut({
            scope: 'local'
        });

    } catch (error) {

        console.error(
            'Error al cerrar sesión:',
            error
        );

    }

    resetInterface(message);
}

// Validar y recuperar una sesión
async function loadAuthenticatedSession(session) {

    const currentRequest = ++authRequestId;

    validatingSession = true;
    loginButton.disabled = true;

    try {

        if (!session?.user?.id) {

            throw new Error(
                'No existe una sesión de usuario válida.'
            );

        }

        const userId = session.user.id;

        // Recuperar perfil del usuario
        const {
            data: profile,
            error: profileError
        } = await supabase
            .from('profiles')
            .select('id, name, role, active')
            .eq('id', userId)
            .single();

        if (currentRequest !== authRequestId) return;

        // Comprobar errores del perfil
        if (profileError) {

            // Perfil inexistente
            if (profileError.code === 'PGRST116') {

                await forceLocalSignOut(
                    'No se encontró el perfil del usuario. Contacta al administrador.'
                );

                return;
            }

            // Otros errores pueden ser temporales
            throw profileError;
        }

        if (!profile) {

            await forceLocalSignOut(
                'No se encontró el perfil del usuario.'
            );

            return;
        }

        // Comprobar que el usuario siga activo
        if (!profile.active) {

            await forceLocalSignOut(
                'El usuario está desactivado. Contacta al administrador.'
            );

            return;
        }

        // Recuperar lugares activos
        const {
            data: places,
            error: placesError
        } = await supabase
            .from('places')
            .select('id, name, qr_code')
            .eq('active', true)
            .order('name');

        if (currentRequest !== authRequestId) return;

        if (placesError) {
            throw placesError;
        }

        // Actualizar información del usuario
        authenticatedUserId = userId;
        authenticated = true;

        document.querySelector('#user-name').textContent =
            `Usuario: ${profile.name}`;

        document.querySelector('#user-role').textContent =
            `Rol: ${profile.role}`;

        document.querySelector('#places-count').textContent =
            `Lugares disponibles: ${places.length}`;

        // Actualizar interfaz
        form.hidden = true;

        logoutButton.hidden = false;

        userInfo.hidden = false;

        // Inicializar catálogo
        console.table(places);

        initPlaces(places);

        showStatus(
            'Sesión recuperada y conexión correcta.',
            true
        );

    } catch (error) {

        if (currentRequest !== authRequestId) return;

        console.error(
            'Error al recuperar la sesión:',
            error.message
        );

        // Conservar la sesión ante errores temporales
        resetInterface(
            'No se pudo validar la sesión. La sesión local se conservó. Comprueba tu conexión y vuelve a cargar la página.'
        );

    } finally {

        if (currentRequest === authRequestId) {

            validatingSession = false;

            loginButton.disabled =
                authenticated || !supabase;

        }

    }
}

// Comprobar configuración
if (!supabase) {

    showStatus(
        supabaseConfigError ||
        'Revisa la configuración de Supabase.'
    );

    loginButton.disabled = true;

} else {

    loginButton.disabled = false;

    // Escuchar cambios en la autenticación
    supabase.auth.onAuthStateChange((event, session) => {

        // Usuario que cerró sesión
        if (event === 'SIGNED_OUT') {

            authRequestId++;

            resetInterface(
                'Sesión cerrada correctamente.',
                true
            );

            return;
        }

        // No repetir consultas en cada renovación
        if (
            event === 'TOKEN_REFRESHED' &&
            authenticated &&
            authenticatedUserId === session?.user?.id
        ) {

            return;
        }

        // Recuperar o validar la sesión
        if (
            session &&
            [
                'INITIAL_SESSION',
                'SIGNED_IN',
                'TOKEN_REFRESHED',
                'USER_UPDATED'
            ].includes(event)
        ) {

            // Evitar operaciones asíncronas
            // dentro del callback
            queueMicrotask(() => {

                loadAuthenticatedSession(session);

            });

        }

    });

}

// Iniciar sesión
form.addEventListener('submit', async (event) => {

    event.preventDefault();

    if (!supabase) return;

    const email = emailInput.value.trim();
    const password = passwordInput.value;

    loginButton.disabled = true;

    showStatus('Iniciando sesión...');

    try {

        const { error } =
            await supabase.auth.signInWithPassword({
                email,
                password
            });

        if (error) {
            throw error;
        }

        showStatus(
            'Autenticación correcta. Validando perfil...',
            true
        );

    } catch (error) {

        showStatus(
            'No se pudo iniciar sesión: ' + error.message
        );

    } finally {

        // No conservar la contraseña en el formulario
        passwordInput.value = '';

        if (!authenticated && !validatingSession) {

            loginButton.disabled = !supabase;

        }

    }

});

// Cerrar sesión
logoutButton.addEventListener('click', async () => {

    if (!supabase) return;

    logoutButton.disabled = true;

    showStatus('Cerrando sesión...');

    const { error } = await supabase.auth.signOut({
        scope: 'local'
    });

    if (error) {

        logoutButton.disabled = false;

        showStatus(
            'No se pudo cerrar la sesión: ' + error.message
        );

        return;
    }

    resetInterface(
        'Sesión cerrada correctamente.',
        true
    );

});
