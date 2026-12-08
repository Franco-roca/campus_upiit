import { supabase } from './supabase.js';
import { initPlaces, resetPlaces } from './places.js';


const form = document.querySelector('#login-form');
const loginButton = document.querySelector('#login-button');
const logoutButton = document.querySelector('#logout-button');
const status = document.querySelector('#auth-status');
const userInfo = document.querySelector('#user-info');

// Mostrar mensajes
function showStatus(message, success = false) {
    status.textContent = message;
    status.style.color = success ? '#218838' : '#dc3545';
}

if (!supabase) {
    showStatus('Revisa la configuracion de Supabase.');
    loginButton.disabled = true;
}

// Iniciar sesion
form.addEventListener('submit', async (event) => {
    event.preventDefault();

    if (!supabase) return;

    const email = document.querySelector('#email').value.trim();
    const password = document.querySelector('#password').value;

    loginButton.disabled = true;
    status.textContent = 'Iniciando sesion...';

    let signedIn = false;

    try {
        const { data, error } =
            await supabase.auth.signInWithPassword({
                email,
                password
            });

        if (error) throw error;

        signedIn = true;

        // Recuperar perfil
        const { data: profile, error: profileError } =
            await supabase
                .from('profiles')
                .select('id, name, role, active')
                .eq('id', data.user.id)
                .single();

        if (profileError) throw profileError;

        if (!profile.active) {
            throw new Error('El usuario esta desactivado.');
        }

        // Consultar lugares activos
        const { data: places, error: placesError } =
            await supabase
                .from('places')
                .select('id, name, qr_code')
                .eq('active', true)
                .order('name');

        if (placesError) throw placesError;

        // Mostrar informacion
        document.querySelector('#user-name').textContent =
            `Usuario: ${profile.name}`;

        document.querySelector('#user-role').textContent =
            `Rol: ${profile.role}`;

        document.querySelector('#places-count').textContent =
            `Lugares disponibles: ${places.length}`;

        console.table(places);

        form.hidden = true;
        logoutButton.hidden = false;
        userInfo.hidden = false;

        showStatus('Conexion y autenticacion correctas.', true);
        initPlaces(places);

    } catch (error) {

        if (signedIn) {
            await supabase.auth.signOut({ scope: 'local' });
        }

        showStatus('Error: ' + error.message);

    } finally {

        document.querySelector('#password').value = '';
        loginButton.disabled = false;

    }
});

// Cerrar sesion
logoutButton.addEventListener('click', async () => {

    const { error } = await supabase.auth.signOut({
        scope: 'local'
    });

    if (error) {
        showStatus(error.message);
        return;
    }

    form.hidden = false;
    logoutButton.hidden = true;
    userInfo.hidden = true;

    form.reset();
    resetPlaces();

    showStatus('Sesion cerrada correctamente.', true);
});