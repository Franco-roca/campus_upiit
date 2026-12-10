
import { supabase } from './supabase.js';
import { validStorageUrl } from './storage-url.js';

// Elementos de la interfaz
const panel = document.querySelector('#place-panel');
const select = document.querySelector('#place-select');
const details = document.querySelector('#place-details');
const message = document.querySelector('#place-message');

const image = document.querySelector('#place-image');
const viewer = document.querySelector('#viewer');
const status = document.querySelector('#status');

// Configuración del proyecto Supabase
const configuredUrl = import.meta.env.VITE_SUPABASE_URL;

// Control de consultas
let authenticated = false;
let requestId = 0;

// Nombres de las zonas
const zones = {
    exterior: 'Zona exterior',
    edificio_principal: 'Edificio principal',
    patio_maniobras: 'Patio de maniobras'
};

// Colores de los mensajes
const statusColors = {
    success: '#218838',
    error: '#dc3545',
    info: '#666666'
};

// Formatear textos de la base de datos
function formatText(value) {

    if (
        typeof value !== 'string' ||
        !value.trim()
    ) {
        return 'No especificado';
    }

    const text = value.replaceAll('_', ' ');

    return text.charAt(0).toUpperCase() +
        text.slice(1);
}

// Obtener ubicación del lugar
function formatLocation(place) {

    const zone =
        zones[place.zone] ||
        formatText(place.zone);

    if (place.floor === 0) {
        return `${zone} - Planta baja`;
    }

    if (place.floor === 1) {
        return `${zone} - Planta alta`;
    }

    return zone;
}

// Mostrar estado del modelo
function setModelStatus(text, type = 'info') {

    status.textContent = text;

    status.style.color =
        statusColors[type] || statusColors.info;
}

// Limpiar el contenido anterior
function clearPlace() {

    details.hidden = true;

    image.hidden = true;
    image.removeAttribute('src');

    viewer.hidden = true;
    viewer.removeAttribute('src');

    const arButton =
        viewer.querySelector('[slot="ar-button"]');

    if (arButton) {
        arButton.hidden = false;
    }

    status.textContent = '';
}

// Inicializar el catálogo después del login
export function initPlaces(places) {

    authenticated = true;

    const availablePlaces =
        Array.isArray(places) ? places : [];

    select.replaceChildren(
        new Option('Selecciona un lugar', '')
    );

    availablePlaces.forEach((place) => {

        select.add(
            new Option(place.name, place.qr_code)
        );

    });

    panel.hidden = false;

    message.textContent =
        'Selecciona un lugar para consultar su información.';

    // Comprobar si se recibió un QR en la URL
    const params =
        new URLSearchParams(window.location.search);

    const qr = params.get('qr')?.trim();

    if (qr) {

        if (qr.length > 128) {

            message.textContent =
                'El identificador QR no es válido.';

            return;
        }

        select.value = qr;

        loadPlace(qr);
    }
}

// Limpiar catálogo al cerrar sesión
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

        // Evitar resultados de consultas anteriores
        if (
            currentRequest !== requestId ||
            !authenticated
        ) {
            return;
        }

        if (error) {
            throw error;
        }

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
        ) {
            return;
        }

        message.textContent =
            'No se pudo recuperar la información del lugar.';

        console.error(
            'Error de consulta:',
            error.message
        );
    }
}

// Mostrar información recuperada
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

    // Mostrar fotografía si existe
    const imageUrl =
        validStorageUrl(place.image_url, configuredUrl);

    if (imageUrl) {

        image.alt =
            `Fotografía de ${place.name}`;

        image.hidden = false;

        image.src = imageUrl;

    } else if (place.image_url) {

        console.warn(
            'La dirección de la fotografía no está permitida.'
        );
    }

    // Mostrar modelo tridimensional si existe
    const modelUrl =
        validStorageUrl(place.model_url, configuredUrl);

    if (modelUrl) {

        viewer.alt =
            `Modelo tridimensional de ${place.name}`;

        viewer.hidden = false;

        const arButton =
            viewer.querySelector('[slot="ar-button"]');

        if (arButton) {
            arButton.hidden = false;
        }

        setModelStatus(
            'Cargando modelo 3D...',
            'info'
        );

        // Cargar automáticamente el modelo
        viewer.src = modelUrl;

    } else if (place.model_url) {

        viewer.hidden = true;

        setModelStatus(
            'La dirección del modelo no es válida o no pertenece al Storage configurado.',
            'error'
        );

        console.warn(
            'Dirección de modelo rechazada:',
            place.model_url
        );

    } else {

        viewer.hidden = true;

        setModelStatus(
            'Este lugar todavía no cuenta con un modelo 3D.',
            'info'
        );
    }

    console.log('Lugar recuperado:', place);
}

// Detectar selección manual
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

// Manejar errores de fotografías
image.addEventListener('error', () => {

    image.hidden = true;

    console.warn(
        'No se pudo cargar la fotografía del lugar.'
    );
});

// Detectar carga del modelo 3D
viewer.addEventListener('load', () => {

    if (viewer.hidden) return;

    const arButton =
        viewer.querySelector('[slot="ar-button"]');

    if (viewer.canActivateAR === false) {

        if (arButton) {
            arButton.hidden = true;
        }

        setModelStatus(
            'Modelo 3D cargado correctamente. Este dispositivo o navegador no dispone de un modo AR compatible.',
            'info'
        );

    } else if (viewer.canActivateAR === true) {

        if (arButton) {
            arButton.hidden = false;
        }

        setModelStatus(
            'Modelo 3D cargado. El visor detecta un modo AR compatible.',
            'success'
        );

    } else {

        setModelStatus(
            'Modelo 3D cargado correctamente. Puedes girarlo y acercarlo.',
            'success'
        );
    }

});

// Manejar errores del modelo
viewer.addEventListener('error', () => {

    if (viewer.hidden) return;

    viewer.hidden = true;

    setModelStatus(
        'No se pudo cargar el modelo 3D. Comprueba el archivo y la conexión con Storage.',
        'error'
    );

});

// Detectar estados de realidad aumentada
viewer.addEventListener('ar-status', (event) => {

    const arStatus = event.detail.status;

    console.log('Estado AR:', arStatus);

    if (arStatus === 'session-started') {

        setModelStatus(
            'La experiencia de realidad aumentada ha iniciado.',
            'success'
        );

    } else if (arStatus === 'object-placed') {

        setModelStatus(
            'El modelo se ha colocado correctamente en el entorno.',
            'success'
        );

    } else if (arStatus === 'failed') {

        setModelStatus(
            'No se pudo iniciar la realidad aumentada. Puedes continuar visualizando el modelo 3D.',
            'error'
        );
    }

});