-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 1: Backend y autenticacion
-- Integrantes: Juan de Dios y Joel
-- Archivo: seed.sql
-- Descripcion: Catalogo inicial de instalaciones del campus

begin;

insert into public.places (
    name,
    description,
    category,
    zone,
    building,
    floor,
    qr_code,
    active
)
values

-- Zona exterior

(
    'Estacionamiento',
    'Area de estacionamiento del campus.',
    'estacionamiento',
    'exterior',
    null,
    null,
    'estacionamiento',
    true
),
(
    'Entrada principal',
    'Acceso principal a las instalaciones de la UPIIT.',
    'acceso',
    'exterior',
    null,
    null,
    'entrada-principal',
    true
),
(
    'Patio principal',
    'Espacio comun ubicado en la zona principal del campus.',
    'area_comun',
    'exterior',
    null,
    null,
    'patio-principal',
    true
),

-- Edificio principal: planta baja

(
    'Entrada del edificio',
    'Acceso al edificio principal de la UPIIT.',
    'acceso',
    'edificio_principal',
    'principal',
    0,
    'entrada-edificio',
    true
),
(
    'Lobby',
    'Area de recepcion y circulacion del edificio principal.',
    'area_comun',
    'edificio_principal',
    'principal',
    0,
    'lobby',
    true
),
(
    'Laboratorio de electrónica',
    'Espacio destinado a practicas de electronica.',
    'laboratorio',
    'edificio_principal',
    'principal',
    0,
    'lab-electronica',
    true
),
(
    'Laboratorio de física',
    'Espacio destinado a practicas experimentales de fisica.',
    'laboratorio',
    'edificio_principal',
    'principal',
    0,
    'lab-fisica',
    true
),
(
    'Laboratorio de química',
    'Espacio destinado a practicas de quimica.',
    'laboratorio',
    'edificio_principal',
    'principal',
    0,
    'lab-quimica',
    true
),
(
    'Laboratorio de biología',
    'Espacio destinado a practicas de biologia.',
    'laboratorio',
    'edificio_principal',
    'principal',
    0,
    'lab-biologia',
    true
),
(
    'Baños de planta baja',
    'Sanitarios ubicados en la planta baja del edificio.',
    'sanitarios',
    'edificio_principal',
    'principal',
    0,
    'banos-pb',
    true
),

-- Edificio principal: planta alta

(
    'Ventanillas',
    'Area de atencion y servicios administrativos.',
    'administrativo',
    'edificio_principal',
    'principal',
    1,
    'ventanillas',
    true
),
(
    'Laboratorio de cómputo 1',
    'Primer laboratorio destinado a actividades informaticas.',
    'laboratorio',
    'edificio_principal',
    'principal',
    1,
    'lab-computo-1',
    true
),
(
    'Laboratorio de cómputo 2',
    'Segundo laboratorio destinado a actividades informaticas.',
    'laboratorio',
    'edificio_principal',
    'principal',
    1,
    'lab-computo-2',
    true
),
(
    'Laboratorio de cómputo 3',
    'Tercer laboratorio destinado a actividades informaticas.',
    'laboratorio',
    'edificio_principal',
    'principal',
    1,
    'lab-computo-3',
    true
),
(
    'Sala de maestros',
    'Espacio destinado al personal docente.',
    'administrativo',
    'edificio_principal',
    'principal',
    1,
    'sala-maestros',
    true
),
(
    'Baños de planta alta',
    'Sanitarios ubicados en la planta alta del edificio.',
    'sanitarios',
    'edificio_principal',
    'principal',
    1,
    'banos-pa',
    true
),

-- Zona del patio de maniobras

(
    'Baños del patio de maniobras',
    'Sanitarios ubicados en la zona del patio de maniobras.',
    'sanitarios',
    'patio_maniobras',
    null,
    null,
    'banos-patio-maniobras',
    true
),
(
    'Patio de maniobras',
    'Espacio abierto del campus identificado como patio de maniobras.',
    'area_comun',
    'patio_maniobras',
    null,
    null,
    'patio-maniobras',
    true
),
(
    'Pasillo',
    'Zona de circulacion peatonal.',
    'circulacion',
    'patio_maniobras',
    null,
    null,
    'pasillo',
    true
),
(
    'Salones',
    'Conjunto de salones destinados a actividades academicas.',
    'academico',
    'patio_maniobras',
    null,
    null,
    'salones',
    true
),
(
    'Salones de fondo',
    'Conjunto de salones ubicados al fondo de esta zona.',
    'academico',
    'patio_maniobras',
    null,
    null,
    'salones-fondo',
    true
)

on conflict (qr_code) do nothing;

commit;