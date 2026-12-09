import test from 'node:test';
import assert from 'node:assert/strict';

import { validStorageUrl } from '../src/storage-url.js';

const localUrl = 'http://127.0.0.1:55421';

const remoteUrl = 'https://campus.supabase.co';

test('Acepta una URL HTTPS del proyecto configurado', () => {

    const url =
        `${remoteUrl}/storage/v1/object/public/place-models/cubo.glb`;

    assert.equal(
        validStorageUrl(url, remoteUrl),
        url
    );

});

test('Acepta HTTP cuando utiliza loopback local', () => {

    const url =
        `${localUrl}/storage/v1/object/public/place-models/cubo.glb`;

    assert.equal(
        validStorageUrl(url, localUrl),
        url
    );

});

test('Rechaza HTTP en servidores externos', () => {

    const url =
        'http://192.168.1.20:55421/storage/v1/object/public/model.glb';

    assert.equal(
        validStorageUrl(url, url),
        null
    );

});

test('Rechaza URLs de otro proyecto Supabase', () => {

    const url =
        'https://otro-proyecto.supabase.co/storage/v1/object/public/model.glb';

    assert.equal(
        validStorageUrl(url, remoteUrl),
        null
    );

});

test('Rechaza rutas que no pertenecen a Storage', () => {

    const url =
        `${remoteUrl}/rest/v1/places`;

    assert.equal(
        validStorageUrl(url, remoteUrl),
        null
    );

});

test('Rechaza URLs que contienen credenciales', () => {

    const url =
        `https://usuario:clave@campus.supabase.co/storage/v1/object/public/model.glb`;

    assert.equal(
        validStorageUrl(url, remoteUrl),
        null
    );

});

test('Rechaza URLs con fragmentos', () => {

    const url =
        `${remoteUrl}/storage/v1/object/public/model.glb#fragmento`;

    assert.equal(
        validStorageUrl(url, remoteUrl),
        null
    );

});

test('Rechaza direcciones vacías', () => {

    assert.equal(
        validStorageUrl('', remoteUrl),
        null
    );

});

test('Rechaza configuraciones inválidas', () => {

    assert.equal(
        validStorageUrl(
            `${remoteUrl}/storage/v1/object/public/model.glb`,
            'direccion-invalida'
        ),
        null
    );

});