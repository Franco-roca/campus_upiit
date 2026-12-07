/*
 * Visor básico de planos UPIIT (Sprint 3) — sin dependencias.
 * - Carga el SVG base de la planta elegida (data/places.json → vistas) y lo inserta como <svg> anidado con su viewBox
 *   original en identidad: las coordenadas del lienzo = coordenadas del SVG base.
 * - El zoom y el desplazamiento cambian solo el viewBox del lienzo externo.
 * - Las coordenadas normalizadas se calculan siempre respecto al viewBox COMPLETO
 *   del SVG base (incluye márgenes), invirtiendo la transformación de pantalla.
 * - No escribe en Supabase ni registra visitas.
 */
(function () {
  'use strict';

  const SVG_NS = 'http://www.w3.org/2000/svg';

  // Vistas disponibles: se construyen a partir de data/places.json ("vistas").
  let VISTAS = {};
  let VISTA = null;   // vista mostrada
  let PLACES = [];    // catálogo oficial (21)
  let cargaActual = 0; // evita que una carga lenta sobrescriba otra más reciente
  let VISTAS_DATOS = {}; // vistas tal como están en places.json (para el editor)
  let EDITOR = null;     // editor de coordenadas (maps/editor.js), si está cargado

  function normalizarVista(id, v) {
    const u = Number(v.unidades_por_metro) || 20;
    const [ox, oy] = Array.isArray(v.origen_edificio) ? v.origen_edificio : [40, 40];
    const [am, alm] = Array.isArray(v.edificio_m) ? v.edificio_m : [28, 33];
    return {
      id: id,
      titulo: v.titulo || id,
      tipo: v.tipo === 'general' ? 'general' : 'plano', // 'general' = vista de navegación sin lugares propios
      svg: v.svg,
      zone: v.zone,
      floor: v.floor,
      viewBoxDeclarado: v.viewBox,
      congelado: v.viewBox_congelado === true,
      version: v.coordenadas_version || null,
      esperados: v.lugares_esperados,
      origenEdificio: { x: ox, y: oy }, // traslado del grupo #edificio
      unidadesPorMetro: u,
      edificio: { ancho: am * u, alto: alm * u }
    };
  }

  const ZOOM_MIN = 0.5;
  const ZOOM_MAX = 12;

  const lienzo = document.getElementById('lienzo');
  const capaBase = document.getElementById('capa-base');
  const capaCuadricula = document.getElementById('capa-cuadricula');
  const capaResalte = document.getElementById('capa-resalte');
  const mensaje = document.getElementById('mensaje');
  const nivelZoom = document.getElementById('nivel-zoom');
  const salidaVb = document.getElementById('c-vb');
  const salidaNorm = document.getElementById('c-norm');
  const salidaM = document.getElementById('c-m');

  let base = null; // {x, y, w, h} viewBox completo del SVG base
  let vista = null; // viewBox actual del lienzo

  function mostrarMensaje(texto) {
    mensaje.textContent = texto;
    mensaje.hidden = false;
  }

  function parsearViewBox(valor) {
    const n = String(valor || '').trim().split(/[\s,]+/).map(Number);
    if (n.length !== 4 || n.some((v) => !Number.isFinite(v)) || n[2] <= 0 || n[3] <= 0) {
      throw new Error('viewBox inválido: ' + valor);
    }
    return { x: n[0], y: n[1], w: n[2], h: n[3] };
  }

  /* ---------------- viewBox / zoom / desplazamiento ---------------- */

  function aplicarVista() {
    if (EDITOR) queueMicrotask(() => EDITOR.vistaAplicada());
    lienzo.setAttribute('viewBox', [vista.x, vista.y, vista.w, vista.h].join(' '));
    nivelZoom.textContent = Math.round((base.w / vista.w) * 100) + ' %';
  }

  function limitarVista() {
    // Mantiene al menos una parte del plano visible.
    const margenX = vista.w * 0.8;
    const margenY = vista.h * 0.8;
    vista.x = Math.min(Math.max(vista.x, base.x - margenX), base.x + base.w - vista.w + margenX);
    vista.y = Math.min(Math.max(vista.y, base.y - margenY), base.y + base.h - vista.h + margenY);
  }

  function ajustarCompleto() {
    vista = { x: base.x, y: base.y, w: base.w, h: base.h };
    aplicarVista();
  }

  // Ampliar por "factor" manteniendo fijo el punto (px, py) en coordenadas del plano.
  function zoomEn(factor, px, py) {
    const zoomActual = base.w / vista.w;
    const zoomNuevo = Math.min(Math.max(zoomActual * factor, ZOOM_MIN), ZOOM_MAX);
    const f = zoomNuevo / zoomActual;
    if (f === 1) return;
    const w = vista.w / f;
    const h = vista.h / f;
    vista = {
      x: px - (px - vista.x) / f,
      y: py - (py - vista.y) / f,
      w: w,
      h: h
    };
    limitarVista();
    aplicarVista();
  }

  function centroVista() {
    return { x: vista.x + vista.w / 2, y: vista.y + vista.h / 2 };
  }

  // Pantalla -> coordenadas del plano (transformación inversa real, incluye preserveAspectRatio).
  function aPlano(clientX, clientY) {
    const ctm = lienzo.getScreenCTM();
    if (!ctm) return null;
    const p = lienzo.createSVGPoint();
    p.x = clientX;
    p.y = clientY;
    return p.matrixTransform(ctm.inverse());
  }

  function unidadesPorPixel() {
    const ctm = lienzo.getScreenCTM();
    return ctm ? 1 / ctm.a : 1;
  }

  /* ---------------- Coordenadas del cursor ---------------- */

  function actualizarCoordenadas(p) {
    if (!p) {
      salidaVb.textContent = salidaNorm.textContent = salidaM.textContent = '—';
      salidaNorm.classList.remove('fuera');
      return;
    }
    const nx = (p.x - base.x) / base.w;
    const ny = (p.y - base.y) / base.h;
    const mx = (p.x - VISTA.origenEdificio.x) / VISTA.unidadesPorMetro;
    const my = (p.y - VISTA.origenEdificio.y) / VISTA.unidadesPorMetro;
    const dentro = nx >= 0 && nx <= 1 && ny >= 0 && ny <= 1;
    salidaVb.textContent = p.x.toFixed(1) + ', ' + p.y.toFixed(1);
    salidaNorm.textContent = nx.toFixed(4) + ', ' + ny.toFixed(4) + (dentro ? '' : ' (fuera)');
    salidaNorm.classList.toggle('fuera', !dentro);
    const fmt = (v) => (Math.abs(v) < 0.05 ? 0 : v).toFixed(1); // evita "-0.0"
    salidaM.textContent = VISTA.tipo === 'general' ? 'no aplica en el mapa general' : fmt(mx) + ' m, ' + fmt(my) + ' m';
  }

  /* ---------------- Interacción: puntero, rueda, teclado ---------------- */

  const punteros = new Map();
  let arrastre = null;
  let pellizco = null;

  // La captura de puntero es una mejora: si el navegador la rechaza, el gesto continúa igual.
  function capturar(id) { try { lienzo.setPointerCapture(id); } catch (err) { /* puntero no capturable */ } }

  lienzo.addEventListener('pointerdown', (e) => {
    if (!base) return;
    if (EDITOR && EDITOR.pointerDown(e)) { capturar(e.pointerId); return; }
    capturar(e.pointerId);
    punteros.set(e.pointerId, { x: e.clientX, y: e.clientY });
    if (punteros.size === 1) {
      arrastre = { x: e.clientX, y: e.clientY, vx: vista.x, vy: vista.y, upp: unidadesPorPixel(), origen: e.target, movido: 0 };
      lienzo.classList.add('arrastrando');
    } else if (punteros.size === 2) {
      arrastre = null;
      const [a, b] = [...punteros.values()];
      pellizco = { d: Math.hypot(a.x - b.x, a.y - b.y) };
    }
  });

  lienzo.addEventListener('pointermove', (e) => {
    if (!base) return;
    actualizarCoordenadas(aPlano(e.clientX, e.clientY));
    if (EDITOR && EDITOR.pointerMove(e)) return;
    if (!punteros.has(e.pointerId)) return;
    punteros.set(e.pointerId, { x: e.clientX, y: e.clientY });

    if (pellizco && punteros.size === 2) {
      const [a, b] = [...punteros.values()];
      const d = Math.hypot(a.x - b.x, a.y - b.y);
      if (pellizco.d > 0 && d > 0) {
        const medio = aPlano((a.x + b.x) / 2, (a.y + b.y) / 2);
        if (medio) zoomEn(d / pellizco.d, medio.x, medio.y);
      }
      pellizco.d = d;
    } else if (arrastre) {
      arrastre.movido = Math.max(arrastre.movido || 0, Math.hypot(e.clientX - arrastre.x, e.clientY - arrastre.y));
      vista.x = arrastre.vx - (e.clientX - arrastre.x) * arrastre.upp;
      vista.y = arrastre.vy - (e.clientY - arrastre.y) * arrastre.upp;
      limitarVista();
      aplicarVista();
    }
  });

  // Elemento de navegación (data-vista-destino) del SVG base que contiene a 'el', si existe.
  function destinoDe(el) {
    const d = el && el.closest ? el.closest('[data-vista-destino]') : null;
    return d && capaBase.contains(d) && VISTAS[d.getAttribute('data-vista-destino')] ? d.getAttribute('data-vista-destino') : null;
  }

  function navegar(id) {
    history.replaceState(null, '', '?vista=' + encodeURIComponent(id));
    cargarVista(id).catch((err) => { mostrarMensaje('Error: ' + err.message); console.error(err); });
  }

  function soltar(e) {
    if (EDITOR && EDITOR.pointerUp(e)) return;
    punteros.delete(e.pointerId);
    if (punteros.size < 2) pellizco = null;
    if (punteros.size === 0) {
      // Un clic corto (sin desplazar el plano) sobre una zona de navegación abre su plano.
      const corto = e.type === 'pointerup' && arrastre && arrastre.movido < 5;
      const destino = corto ? destinoDe(arrastre.origen) : null;
      arrastre = null;
      if (destino) { lienzo.classList.remove('arrastrando'); navegar(destino); return; }
      if (corto && EDITOR) EDITOR.clicCorto(e);
      lienzo.classList.remove('arrastrando');
    } else if (punteros.size === 1) {
      const [p] = [...punteros.values()];
      arrastre = { x: p.x, y: p.y, vx: vista.x, vy: vista.y, upp: unidadesPorPixel() };
    }
  }
  lienzo.addEventListener('pointerup', soltar);
  lienzo.addEventListener('pointercancel', soltar);
  lienzo.addEventListener('pointerleave', () => actualizarCoordenadas(null));

  lienzo.addEventListener('wheel', (e) => {
    if (!base) return;
    e.preventDefault();
    const p = aPlano(e.clientX, e.clientY);
    if (!p) return;
    const delta = e.deltaMode === 1 ? e.deltaY * 16 : e.deltaY;
    zoomEn(Math.exp(-delta * 0.0015), p.x, p.y);
  }, { passive: false });

  document.getElementById('btn-acercar').addEventListener('click', () => {
    const c = centroVista(); zoomEn(1.25, c.x, c.y);
  });
  document.getElementById('btn-alejar').addEventListener('click', () => {
    const c = centroVista(); zoomEn(0.8, c.x, c.y);
  });
  document.getElementById('btn-ajustar').addEventListener('click', ajustarCompleto);

  document.addEventListener('keydown', (e) => {
    const objetivo = e.target && e.target.closest ? e.target : null; // el destino puede ser document
    if (!base || (objetivo && objetivo.closest('input, textarea, select'))) return;
    if ((e.key === 'Enter' || e.key === ' ') && destinoDe(objetivo)) { e.preventDefault(); navegar(destinoDe(objetivo)); return; }
    if (EDITOR && (e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'z') { e.preventDefault(); EDITOR.deshacer(); return; }
    const c = centroVista();
    const paso = vista.w * 0.1;
    switch (e.key) {
      case '+': case '=': zoomEn(1.25, c.x, c.y); break;
      case '-': case '_': zoomEn(0.8, c.x, c.y); break;
      case '0': ajustarCompleto(); break;
      case 'ArrowLeft': vista.x -= paso; break;
      case 'ArrowRight': vista.x += paso; break;
      case 'ArrowUp': vista.y -= paso; break;
      case 'ArrowDown': vista.y += paso; break;
      default: return;
    }
    if (e.key.startsWith('Arrow')) { limitarVista(); aplicarVista(); }
    e.preventDefault();
  });

  /* ---------------- Capa dinámica: cuadrícula y resaltado ---------------- */

  function crear(nombre, attrs) {
    const el = document.createElementNS(SVG_NS, nombre);
    for (const k in attrs) el.setAttribute(k, attrs[k]);
    return el;
  }

  function dibujarCuadricula() {
    capaCuadricula.replaceChildren();
    const o = VISTA.origenEdificio;
    const u = VISTA.unidadesPorMetro;
    const { ancho, alto } = VISTA.edificio;
    for (let i = 0; i * u <= ancho; i++) {
      capaCuadricula.appendChild(crear('line', {
        class: 'cuadricula' + (i % 5 === 0 ? ' mayor' : ''),
        x1: o.x + i * u, y1: o.y, x2: o.x + i * u, y2: o.y + alto
      }));
    }
    for (let j = 0; j * u <= alto; j++) {
      capaCuadricula.appendChild(crear('line', {
        class: 'cuadricula' + (j % 5 === 0 ? ' mayor' : ''),
        x1: o.x, y1: o.y + j * u, x2: o.x + ancho, y2: o.y + j * u
      }));
    }
  }

  document.getElementById('chk-cuadricula').addEventListener('change', (e) => {
    // El atributo HTML "hidden" no aplica a elementos SVG: se usa display.
    capaCuadricula.setAttribute('display', e.target.checked ? 'inline' : 'none');
  });

  // Caja del elemento expresada en coordenadas del lienzo (independiente del zoom).
  function cajaEnLienzo(el) {
    const bb = el.getBBox();
    const m = lienzo.getScreenCTM().inverse().multiply(el.getScreenCTM());
    const esquinas = [
      [bb.x, bb.y], [bb.x + bb.width, bb.y],
      [bb.x, bb.y + bb.height], [bb.x + bb.width, bb.y + bb.height]
    ].map(([x, y]) => {
      const p = lienzo.createSVGPoint();
      p.x = x; p.y = y;
      return p.matrixTransform(m);
    });
    const xs = esquinas.map((p) => p.x);
    const ys = esquinas.map((p) => p.y);
    return { x: Math.min(...xs), y: Math.min(...ys), w: Math.max(...xs) - Math.min(...xs), h: Math.max(...ys) - Math.min(...ys) };
  }

  const FORMAS = 'path, rect, polygon, circle, ellipse';

  // Forma que representa el contorno real del lugar: el propio elemento si es una
  // forma simple; en un grupo, su forma principal si cubre al menos el 60 % de la
  // caja del grupo (p. ej. la rampa). Si no hay una forma así, devuelve null.
  function formaContorno(el) {
    if (el.matches(FORMAS)) return el;
    const caja = el.getBBox();
    const areaGrupo = caja.width * caja.height;
    if (!areaGrupo) return null;
    let mejor = null, mejorArea = 0;
    for (const s of el.querySelectorAll(FORMAS)) {
      const b = s.getBBox();
      const a = b.width * b.height;
      if (a > mejorArea) { mejor = s; mejorArea = a; }
    }
    return mejor && mejorArea / areaGrupo >= 0.6 ? mejor : null;
  }

  function resaltar(qr) {
    capaResalte.replaceChildren();
    if (!qr) return;
    const el = capaBase.querySelector('[data-qr="' + CSS.escape(qr) + '"]');
    if (!el) return;
    const forma = formaContorno(el);
    if (forma) {
      // Copia de la geometría (sin ids, clases ni datos) en la capa dinámica, llevada a
      // coordenadas del lienzo con la misma matriz que la forma original: el SVG base no cambia.
      const m = lienzo.getScreenCTM().inverse().multiply(forma.getScreenCTM());
      const copia = document.createElementNS(SVG_NS, forma.localName);
      for (const a of ['d', 'x', 'y', 'width', 'height', 'rx', 'ry', 'points', 'cx', 'cy', 'r']) {
        if (forma.hasAttribute(a)) copia.setAttribute(a, forma.getAttribute(a));
      }
      copia.setAttribute('class', 'resalte');
      copia.setAttribute('transform', `matrix(${m.a} ${m.b} ${m.c} ${m.d} ${m.e} ${m.f})`);
      capaResalte.appendChild(copia);
      return;
    }
    const c = cajaEnLienzo(el);
    const pad = 3;
    capaResalte.appendChild(crear('rect', {
      class: 'resalte', x: c.x - pad, y: c.y - pad, width: c.w + pad * 2, height: c.h + pad * 2, rx: 3
    }));
  }

  /* ---------------- Catálogo oficial ---------------- */

  function pintarZonas(places) {
    const lista = document.getElementById('lista-lugares');
    const resumen = document.getElementById('resumen-conteo');
    lista.replaceChildren();
    document.getElementById('titulo-lugares').textContent = 'Zonas del campus';
    const planos = Object.values(VISTAS).filter((v) => v.tipo === 'plano');
    let total = 0;
    planos.forEach((v) => {
      const n = places.filter((p) => p.zone === v.zone && p.floor === v.floor).length;
      total += n;
      const li = document.createElement('li');
      const btn = document.createElement('button');
      btn.type = 'button';
      const nombre = document.createElement('span');
      nombre.textContent = v.titulo + ' ▸';
      const det = document.createElement('span');
      det.className = 'qr';
      det.textContent = n + ' lugares oficiales · abrir plano';
      btn.append(nombre, det);
      btn.addEventListener('click', () => navegar(v.id));
      li.appendChild(btn);
      lista.appendChild(li);
    });
    const qrEnGeneral = capaBase.querySelectorAll('[data-qr]').length;
    resumen.textContent = total + ' lugares oficiales en ' + planos.length + ' planos (' + places.length + ' en el catálogo). El mapa general no tiene lugares propios' +
      (qrEnGeneral ? ' · AVISO: ' + qrEnGeneral + ' data-qr en el SVG general' : '') + '.';
  }

  function pintarLista(places) {
    if (VISTA.tipo === 'general') { pintarZonas(places); return; }
    const lista = document.getElementById('lista-lugares');
    const resumen = document.getElementById('resumen-conteo');
    lista.replaceChildren();
    document.getElementById('titulo-lugares').textContent = 'Lugares oficiales (' + VISTA.titulo.toLowerCase() + ')';
    const propios = places.filter((p) => p.zone === VISTA.zone && p.floor === VISTA.floor);
    const enSvg = new Set([...capaBase.querySelectorAll('[data-qr]')].map((el) => el.getAttribute('data-qr')));
    let seleccionado = null;

    propios.forEach((p) => {
      const li = document.createElement('li');
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.setAttribute('aria-pressed', 'false');
      const nombre = document.createElement('span');
      nombre.textContent = p.label_plano ? p.name + ' — ' + p.label_plano : p.name;
      const qr = document.createElement('span');
      qr.className = 'qr';
      qr.textContent = p.qr_code + (p.map_x == null ? ' · coordenadas pendientes' : '');
      btn.append(nombre, qr);
      if (!enSvg.has(p.qr_code)) {
        const falta = document.createElement('span');
        falta.className = 'qr falta';
        falta.textContent = 'sin espacio asociado en el SVG';
        btn.append(falta);
      }
      btn.addEventListener('click', () => {
        const activo = seleccionado === btn;
        if (seleccionado) seleccionado.setAttribute('aria-pressed', 'false');
        seleccionado = activo ? null : btn;
        btn.setAttribute('aria-pressed', String(!activo));
        resaltar(activo ? null : p.qr_code);
      });
      li.appendChild(btn);
      lista.appendChild(li);
    });

    const extra = [...enSvg].filter((qr) => !propios.some((p) => p.qr_code === qr));
    resumen.textContent = propios.length + ' lugares oficiales en esta vista (esperados ' + VISTA.esperados + ') · ' +
      places.length + ' en el catálogo (esperados 21)' +
      (extra.length ? ' · data-qr no oficiales en SVG: ' + extra.join(', ') : '');
  }

  /* ---------------- Carga y cambio de planta ---------------- */

  async function obtenerSvg(ruta) {
    const resp = await fetch(ruta, { cache: 'no-store' });
    if (!resp.ok) throw new Error('No se pudo cargar ' + ruta + ' (' + resp.status + ')');
    const doc = new DOMParser().parseFromString(await resp.text(), 'image/svg+xml');
    if (doc.querySelector('parsererror')) throw new Error(ruta + ' no es XML válido');
    return document.importNode(doc.documentElement, true);
  }

  function actualizarEncabezado() {
    document.getElementById('titulo-vista').textContent = VISTA.titulo;
    document.title = 'UPIIT · ' + VISTA.titulo + ' · Visor de planos';
    document.getElementById('contenedor-lienzo').setAttribute('aria-label', 'Plano de ' + VISTA.titulo.toLowerCase());
    document.getElementById('estado-vista').textContent = VISTA.congelado ? 'Plano esquemático' : 'preliminar';
    document.getElementById('nota-viewbox').textContent = 'viewBox ' + [base.x, base.y, base.w, base.h].join(' ') +
      (VISTA.tipo === 'general' ? ' · aprobado para navegación esquemática, sin escala geográfica'
        : VISTA.congelado ? ' · congelado (coordenadas v' + VISTA.version + ')' : ' · preliminar, aún no congelado');
    const general = VISTA.tipo === 'general';
    const chk = document.getElementById('chk-cuadricula');
    if (general) { chk.checked = false; capaCuadricula.setAttribute('display', 'none'); }
    chk.disabled = general;
    document.getElementById('etiqueta-cuadricula').title = general ? 'No disponible en el mapa general: la relación métrica entre zonas no está verificada' : '';
    document.getElementById('nota-lista').textContent = general
      ? 'Selecciona una zona en el mapa o en esta lista para abrir su plano.'
      : 'Sin marcadores todavía. Selecciona uno para resaltar su espacio.';
    for (const b of document.querySelectorAll('#selector-vista button')) {
      b.setAttribute('aria-pressed', String(b.dataset.vista === VISTA.id));
    }
  }

  async function cargarVista(id) {
    const destino = VISTAS[id];
    if (!destino) throw new Error('Vista desconocida: ' + id);
    const miCarga = ++cargaActual;
    const raiz = await obtenerSvg(destino.svg);
    if (miCarga !== cargaActual) return; // llegó otra selección mientras se cargaba

    const vb = parsearViewBox(raiz.getAttribute('viewBox'));
    raiz.setAttribute('x', vb.x);
    raiz.setAttribute('y', vb.y);
    raiz.setAttribute('width', vb.w);
    raiz.setAttribute('height', vb.h);

    // Reinicia estado de interacción y capa dinámica antes de cambiar de plano.
    punteros.clear();
    arrastre = null;
    pellizco = null;
    lienzo.classList.remove('arrastrando');
    capaResalte.replaceChildren();
    actualizarCoordenadas(null);

    VISTA = destino;
    base = vb;
    capaBase.replaceChildren(raiz);
    dibujarCuadricula();
    ajustarCompleto();
    actualizarEncabezado();
    pintarLista(PLACES);
    mensaje.hidden = true;
    if (EDITOR) EDITOR.vistaCargada();
  }

  function crearSelector() {
    const cont = document.getElementById('selector-vista');
    cont.replaceChildren();
    for (const v of Object.values(VISTAS)) {
      const b = document.createElement('button');
      b.type = 'button';
      b.dataset.vista = v.id;
      b.textContent = v.titulo;
      b.setAttribute('aria-pressed', 'false');
      b.addEventListener('click', () => {
        if (VISTA && VISTA.id === v.id) return;
        navegar(v.id); // misma ruta que la navegación desde el mapa (actualiza ?vista=)
      });
      cont.appendChild(b);
    }
  }

  async function iniciar() {
    if (location.protocol === 'file:') {
      mostrarMensaje('Abre el visor con el servidor local: node scripts/serve-maps.mjs');
      return;
    }
    try {
      const resp = await fetch('data/places.json', { cache: 'no-store' });
      if (!resp.ok) throw new Error('No se pudo cargar places.json (' + resp.status + ')');
      const datos = await resp.json();
      PLACES = Array.isArray(datos.places) ? datos.places : [];
      VISTAS = {};
      VISTAS_DATOS = datos.vistas || {};
      for (const [id, v] of Object.entries(datos.vistas || {})) VISTAS[id] = normalizarVista(id, v);
      if (!Object.keys(VISTAS).length) throw new Error('places.json no define vistas');
      crearSelector();
      // ?vista=planta_alta permite abrir directamente una planta (no se usan tokens en la URL).
      const pedida = new URLSearchParams(location.search).get('vista');
      await cargarVista(VISTAS[pedida] ? pedida : Object.keys(VISTAS)[0]);
    } catch (err) {
      mostrarMensaje('Error: ' + err.message);
      console.error(err);
    }
  }

  window.UPIIT = {
    aPlano: aPlano,
    unidadesPorPixel: unidadesPorPixel,
    vista: () => VISTA,
    viewBoxCargado: () => (base ? { x: base.x, y: base.y, w: base.w, h: base.h } : null),
    vistasDatos: () => VISTAS_DATOS,
    lugares: () => PLACES,
    navegar: navegar,
    registrarEditor(editor) { EDITOR = editor; if (VISTA) editor.vistaCargada(); }
  };

  iniciar();
})();
