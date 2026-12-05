import { supabase } from './supabase.js';

// Elementos de la interfaz
const panel = document.querySelector('#place-panel');
const select = document.querySelector('#place-select');
const details = document.querySelector('#place-details');
const message = document.querySelector('#place-message');

const image = document.querySelector('#place-image');
const viewer = document.querySelector('#viewer');
const status = document.querySelector('#status');

// Control de las consultas
let authenticated = false;
let requestId = 0;

// Nombres de las zonas
const zones = {
    exterior: 'Zona exterior',
    edificio_principal: 'Edificio principal',
    patio_maniobras: 'Patio de maniobras'
};

// Formatear textos de la base de datos
function formatText(value) {

    if (!value) return 'No especificado';

    const text = value.replaceAll('_', ' ');

    return text.charAt(0).toUpperCase() + text.slice(1);
}

// Obtener la ubicacion del lugar
function formatLocation(place) {

    const zone = zones[place.zone] || formatText(place.zone);

    if (place.floor === 0) {
        return `${zone} - Planta baja`;
    }

    if (place.floor === 1) {
        return `${zone} - Planta alta`;
    }

    return zone;
}

// Validar direcciones de contenido multimedia
function validUrl(value) {

    if (!value) return null;

    try {

        const url = new URL(value);

        return url.protocol === 'https:' ? url.href : null;

    } catch {
        return null;
    }
}

// Limpiar el contenido anterior
function clearPlace() {

    details.hidden = true;

    image.hidden = true;
    image.removeAttribute('src');

    viewer.hidden = true;
    viewer.removeAttribute('src');

    status.textContent = '';
}

// Inicializar el catalogo despues del login
export function initPlaces(places) {

    authenticated = true;

    select.replaceChildren(
        new Option('Selecciona un lugar', '')
    );

    places.forEach((place) => {

        select.add(
            new Option(place.name, place.qr_code)
        );

    });

    panel.hidden = false;

    message.textContent =
        'Selecciona un lugar para consultar su información.';

    // Comprobar si se recibio un QR en la URL
    const params = new URLSearchParams(window.location.search);
    const qr = params.get('qr');

    if (qr) {

        select.value = qr;
        loadPlace(qr);

    }
}

// Limpiar el catalogo al cerrar sesion
export function resetPlaces() {

    authenticated = false;

    // Invalidar consultas pendientes
    requestId++;

    clearPlace();

    select.replaceChildren(
        new Option('Selecciona un lugar', '')
    );

    panel.hidden = true;
    message.textContent = '';
}

// Consultar un lugar mediante su identificador QR
async function loadPlace(qr) {

    if (!authenticated || !supabase) return;

    const currentRequest = ++requestId;

    clearPlace();

    if (!qr) {

        message.textContent =
            'Selecciona un lugar del campus.';

        return;
    }

    message.textContent = 'Consultando lugar...';

    try {

        const { data: place, error } =
            await supabase
                .from('places')
                .select(`
                    id,
                    name,
                    description,
                    category,
                    zone,
                    building,
                    floor,
                    image_url,
                    model_url,
                    qr_code,
                    active
                `)
                .eq('qr_code', qr)
                .eq('active', true)
                .maybeSingle();

        // Evitar mostrar resultados de consultas anteriores
        if (
            currentRequest !== requestId ||
            !authenticated
        ) return;

        if (error) throw error;

        if (!place) {

            message.textContent =
                'El lugar no existe o no está disponible.';

            return;
        }

        showPlace(place);

        message.textContent =
            'Información recuperada correctamente.';

    } catch (error) {

        if (
            currentRequest !== requestId ||
            !authenticated
        ) return;

        message.textContent =
            'No se pudo recuperar la información del lugar.';

        console.error('Error de consulta:', error.message);

    }
}

// Mostrar la informacion recuperada
function showPlace(place) {

    document.querySelector('#place-name').textContent =
        place.name;

    document.querySelector('#place-description').textContent =
        place.description;

    document.querySelector('#place-category').textContent =
        `Categoría: ${formatText(place.category)}`;

    document.querySelector('#place-location').textContent =
        `Ubicación: ${formatLocation(place)}`;

    document.querySelector('#place-qr').textContent =
        `Identificador QR: ${place.qr_code}`;

    details.hidden = false;

    // Mostrar fotografia si existe
    const imageUrl = validUrl(place.image_url);

    if (imageUrl) {

        image.alt = `Fotografía de ${place.name}`;
        image.hidden = false;
        image.src = imageUrl;

    }

    // Mostrar modelo tridimensional si existe
    const modelUrl = validUrl(place.model_url);

    if (modelUrl) {

        viewer.alt = `Modelo tridimensional de ${place.name}`;

        status.textContent = 'Cargando modelo 3D...';
        status.style.color = '#666';

        viewer.hidden = false;
        viewer.src = modelUrl;

    } else {

        viewer.hidden = true;

        status.textContent =
            'Este lugar todavía no cuenta con un modelo 3D.';

        status.style.color = '#666';

    }

    console.log('Lugar recuperado:', place);

}

// Detectar la seleccion manual
select.addEventListener('change', () => {

    const qr = select.value;

    const url = new URL(window.location.href);

    if (qr) {

        url.searchParams.set('qr', qr);

    } else {

        url.searchParams.delete('qr');

    }

    window.history.replaceState(null, '', url);

    loadPlace(qr);

});

// Manejar errores de fotografias
image.addEventListener('error', () => {

    image.hidden = true;

});

// Detectar la carga del modelo
viewer.addEventListener('load', () => {

    if (viewer.hidden) return;

    status.textContent =
        'Modelo 3D cargado correctamente.';

    status.style.color = '#218838';

});

// Manejar errores del modelo
viewer.addEventListener('error', () => {

    if (viewer.hidden) return;

    viewer.hidden = true;

    status.textContent =
        'No se pudo cargar el modelo 3D.';

    status.style.color = '#dc3545';

});

// Detectar errores de realidad aumentada
viewer.addEventListener('ar-status', (event) => {

    console.log('Estado AR:', event.detail.status);

    if (event.detail.status === 'failed') {

        status.textContent =
            'No se pudo iniciar la realidad aumentada.';

        status.style.color = '#dc3545';

    }

});