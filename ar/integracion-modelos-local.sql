-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 4 V2: Integracion local de modelos 3D
-- Responsable: Diego
-- Uso exclusivo en Supabase local

BEGIN;

CREATE TEMP TABLE modelos_ar (
    qr TEXT PRIMARY KEY,
    archivo TEXT NOT NULL
);

INSERT INTO modelos_ar VALUES
    ('lab-computo-1', 'computadora.glb'),
    ('lab-computo-2', 'computadora.glb'),
    ('lab-computo-3', 'computadora.glb'),
    ('lab-electronica', 'osciloscopio.glb'),
    ('lab-biologia', 'microscopio-v2.glb'),
    ('lab-fisica', 'pendulo.glb'),
    ('salones', 'escritorio.glb'),
    ('salones-fondo', 'escritorio.glb');

-- Comprobar existencia de los modelos

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM modelos_ar m
        WHERE NOT EXISTS (
            SELECT 1
            FROM storage.objects s
            WHERE s.bucket_id = 'place-models'
            AND s.name = 'campus/' || m.archivo
        )
    ) THEN
        RAISE EXCEPTION 'Faltan modelos en Storage';
    END IF;
END $$;

-- Asociar modelos definitivos

UPDATE public.places AS p
SET model_url =
    'http://127.0.0.1:55421/storage/v1/object/public/place-models/campus/'
    || m.archivo
FROM modelos_ar m
WHERE p.qr_code = m.qr
AND p.active = true
AND (
    p.model_url IS NULL
    OR p.model_url =
        'http://127.0.0.1:55421/storage/v1/object/public/place-models/campus/cubo-prueba.glb'
    OR p.model_url =
        'http://127.0.0.1:55421/storage/v1/object/public/place-models/campus/'
        || m.archivo
);

-- Verificar las ocho asociaciones

DO $$
BEGIN
    IF (
        SELECT COUNT(*)
        FROM public.places p
        JOIN modelos_ar m ON p.qr_code = m.qr
        WHERE p.active = true
        AND p.model_url =
            'http://127.0.0.1:55421/storage/v1/object/public/place-models/campus/'
            || m.archivo
    ) <> 8 THEN
        RAISE EXCEPTION 'No se completaron las ocho asociaciones';
    END IF;
END $$;

COMMIT;

-- Mostrar resultados

SELECT name, qr_code, model_url
FROM public.places
WHERE active = true
AND model_url IS NOT NULL
ORDER BY name;

SELECT
    COUNT(*) AS total_lugares,
    COUNT(model_url) AS lugares_con_modelo,
    COUNT(DISTINCT model_url) AS modelos_unicos,
    COUNT(*) FILTER (
        WHERE model_url IS NULL
    ) AS lugares_sin_modelo
FROM public.places;