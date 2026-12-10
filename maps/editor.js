/*
 * Editor interactivo de coordenadas (UPIIT, Sprint 3) — sin dependencias.
 * Se apoya en el visor (window.UPIIT) y en el núcleo puro (window.EditorNucleo).
 *
 * - Modos: Visualización y Edición (la edición solo existe en los cuatro planos individuales).
 * - Los marcadores viven en #capa-marcadores, una capa dinámica independiente del SVG base;
 *   la punta inferior de cada marcador coincide exactamente con la coordenada registrada.
 * - Gestos en edición: arrastrar el mapa = desplazar; arrastrar un marcador = ajustarlo;
 *   clic corto en el plano = colocar el marcador del lugar seleccionado.
 * - Borrador en localStorage; importación/exportación JSON; exportación SQL revisable.
 * - No escribe en places.json ni en Supabase, y no permite lugares ni qr_code nuevos.
 */
(function () {
  'use strict';

  const V = window.UPIIT;
  const N = window.EditorNucleo;
  if (!V || !N) { console.error('Editor: falta el visor o el núcleo.'); return; }

  const SVG_NS = 'http://www.w3.org/2000/svg';
  const CLAVE = 'upiit-mapas-borrador-v1';
  const MAX_DESHACER = 100;
  const PX_ARRASTRE = 4;
  // Marcador en píxeles de pantalla: punta en (0, 0), cabeza circular arriba.
  const PIN = 'M0,0 C-2.5,-6 -9,-10.5 -9,-18 A9,9 0 1 1 9,-18 C9,-10.5 2.5,-6 0,0 Z';

  const capa = document.getElementById('capa-marcadores');
  const el = (id) => document.getElementById(id);

  const estado = {
    modo: 'visualizacion',
    coords: {},          // borrador: { qr_code: { map_x, map_y } }
    inicial: {},         // valores al abrir el editor o tras la última importación (para "Restablecer")
    seleccionado: null,
    pila: [],            // deshacer: { qr, antes, despues } o { todo: copia }
    mostrar: true,
    arrastre: null,      // { qr, id, x0, y0, antes, tentativa, movido }
    filtro: '',
    cargado: false       // el borrador se lee cuando el catálogo ya está disponible
  };

  const copia = (o) => JSON.parse(JSON.stringify(o));
  const fmt = (v) => v.toFixed(N.DECIMALES);
  const sinAcentos = (t) => t.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase();

  /* ---------------- Estado de la vista ---------------- */

  function vistaPlano() {
    const v = V.vista();
    return v && v.tipo !== 'general' ? v : null;
  }

  // viewBox congelado de la vista actual, solo si coincide con el SVG cargado.
  function viewBoxActual() {
    const v = vistaPlano();
    if (!v) return null;
    const datos = V.vistasDatos()[v.id];
    const cargado = V.viewBoxCargado();
    if (!datos || !cargado) return null;
    const congelado = N.parsearViewBox(datos.viewBox);
    const igual = ['x', 'y', 'w', 'h'].every((k) => Math.abs(congelado[k] - cargado[k]) < 1e-9);
    return igual && datos.viewBox_congelado === true ? congelado : null;
  }

  const enEdicion = () => estado.modo === 'edicion' && !!viewBoxActual();
  const lugaresVista = () => { const v = vistaPlano(); return v ? N.lugaresDeVista(v.id, V.lugares(), V.vistasDatos()) : []; };
  const lugar = (qr) => V.lugares().find((p) => p.qr_code === qr);

  /* ---------------- Persistencia ---------------- */

  function guardar() {
    if (!estado.cargado) return; // nunca sobrescribir el borrador antes de haberlo leído
    try {
      localStorage.setItem(CLAVE, JSON.stringify(N.crearBorrador(estado.coords)));
      el('ed-guardado').textContent = 'Borrador guardado en este navegador · ' + new Date().toLocaleTimeString();
    } catch (err) {
      el('ed-guardado').textContent = 'No se pudo guardar el borrador en este navegador: ' + err.message;
    }
  }

  function cargar() {
    let texto = null;
    try { texto = localStorage.getItem(CLAVE); } catch (err) { texto = null; }
    estado.coords = texto ? N.leerBorrador(texto, V.lugares()) : {};
    estado.inicial = copia(estado.coords);
    estado.cargado = true;
  }

  /* ---------------- Cambios y deshacer ---------------- */

  function aplicar(qr, despues, texto) {
    const antes = estado.coords[qr] ? copia(estado.coords[qr]) : null;
    if (JSON.stringify(antes) === JSON.stringify(despues)) return;
    estado.pila.push({ qr: qr, antes: antes, despues: despues ? copia(despues) : null });
    if (estado.pila.length > MAX_DESHACER) estado.pila.shift();
    if (despues) estado.coords[qr] = copia(despues); else delete estado.coords[qr];
    guardar();
    refrescar();
    if (texto) aviso(texto);
  }

  function aplicarTodo(nuevas, texto) {
    estado.pila.push({ todo: copia(estado.coords) });
    if (estado.pila.length > MAX_DESHACER) estado.pila.shift();
    estado.coords = copia(nuevas);
    guardar();
    refrescar();
    if (texto) aviso(texto);
  }

  function deshacer() {
    const paso = estado.pila.pop();
    if (!paso) { aviso('No hay cambios que deshacer.'); return; }
    if (paso.todo) {
      estado.coords = paso.todo;
      aviso('Se deshizo la última operación sobre el borrador completo.');
    } else {
      if (paso.antes) estado.coords[paso.qr] = paso.antes; else delete estado.coords[paso.qr];
      const p = lugar(paso.qr);
      aviso('Deshecho: ' + (p ? p.name : paso.qr) + (paso.antes ? ' vuelve a su posición anterior.' : ' queda sin coordenadas.'));
    }
    guardar();
    refrescar();
  }

  /* ---------------- Marcadores (capa dinámica) ---------------- */

  function dibujarMarcadores() {
    capa.replaceChildren();
    const vb = viewBoxActual();
    capa.setAttribute('display', estado.mostrar && vb ? 'inline' : 'none');
    if (!vb) return;
    for (const p of lugaresVista()) {
      const c = estado.coords[p.qr_code];
      if (!N.coordenadaValida(c)) continue;
      const g = document.createElementNS(SVG_NS, 'g');
      g.setAttribute('class', 'marcador' + (p.qr_code === estado.seleccionado ? ' seleccionado' : ''));
      g.setAttribute('data-qr', p.qr_code);
      const forma = document.createElementNS(SVG_NS, 'path');
      forma.setAttribute('d', PIN);
      forma.setAttribute('class', 'marcador-forma');
      const punto = document.createElementNS(SVG_NS, 'circle');
      punto.setAttribute('cx', '0'); punto.setAttribute('cy', '-18'); punto.setAttribute('r', '3.6');
      punto.setAttribute('class', 'marcador-punto');
      const titulo = document.createElementNS(SVG_NS, 'title');
      titulo.textContent = p.name + ' (' + p.qr_code + ') · map_x ' + fmt(c.map_x) + ', map_y ' + fmt(c.map_y);
      g.append(titulo, forma, punto);
      capa.appendChild(g);
    }
    posicionarMarcadores();
  }

  // Coloca cada marcador en su coordenada y lo escala para que mida lo mismo en pantalla con cualquier zoom.
  function posicionarMarcadores() {
    const vb = viewBoxActual();
    if (!vb) return;
    const upp = V.unidadesPorPixel();
    for (const g of capa.querySelectorAll('.marcador')) {
      const qr = g.getAttribute('data-qr');
      const a = estado.arrastre && estado.arrastre.qr === qr ? estado.arrastre : null;
      const pt = a && a.punto ? a.punto : N.desnormalizar(estado.coords[qr], vb);
      const s = upp * (g.classList.contains('seleccionado') ? 1.25 : 1);
      g.setAttribute('transform', `translate(${pt.x} ${pt.y}) scale(${s})`);
    }
  }

  /* ---------------- Gestos (llamados por el visor) ---------------- */

  function pointerDown(e) {
    if (!enEdicion() || !estado.mostrar) return false;
    const g = e.target && e.target.closest ? e.target.closest('#capa-marcadores .marcador') : null;
    if (!g) return false;
    const qr = g.getAttribute('data-qr');
    seleccionar(qr, false);
    estado.arrastre = { qr: qr, id: e.pointerId, x0: e.clientX, y0: e.clientY, antes: copia(estado.coords[qr]), tentativa: null, movido: false, punto: null };
    return true;
  }

  function pointerMove(e) {
    const a = estado.arrastre;
    if (!a || e.pointerId !== a.id) return false;
    if (!a.movido && Math.hypot(e.clientX - a.x0, e.clientY - a.y0) < PX_ARRASTRE) return true;
    a.movido = true;
    const p = V.aPlano(e.clientX, e.clientY);
    if (!p) return true;
    a.punto = { x: p.x, y: p.y };
    a.tentativa = N.coordenadaDesdePunto(p, viewBoxActual());
    const g = capa.querySelector('.marcador[data-qr="' + CSS.escape(a.qr) + '"]');
    if (g) g.classList.toggle('invalido', !a.tentativa);
    posicionarMarcadores();
    mostrarSeleccion(a.tentativa);
    return true;
  }

  function pointerUp(e) {
    const a = estado.arrastre;
    if (!a || e.pointerId !== a.id) return false;
    estado.arrastre = null;
    if (!a.movido) { refrescar(); return true; }
    if (e.type === 'pointerup' && a.tentativa) {
      aplicar(a.qr, a.tentativa, 'Marcador ajustado: map_x ' + fmt(a.tentativa.map_x) + ', map_y ' + fmt(a.tentativa.map_y) + '.');
    } else {
      refrescar();
      aviso(e.type === 'pointerup' ? 'Fuera del plano: la coordenada no se guardó y el marcador volvió a su posición.' : 'Arrastre cancelado.', true);
    }
    return true;
  }

  function clicCorto(e) {
    if (!enEdicion()) return false;
    if (!estado.mostrar) { aviso('Activa «Marcadores» para colocar o ajustar marcadores.', true); return true; }
    if (!estado.seleccionado) { aviso('Selecciona primero un lugar en la lista del panel.', true); return true; }
    const c = N.coordenadaDesdePunto(V.aPlano(e.clientX, e.clientY), viewBoxActual());
    if (!c) { aviso('Ese punto está fuera del plano: la coordenada no se guardó.', true); return true; }
    const p = lugar(estado.seleccionado);
    aplicar(estado.seleccionado, c, 'Marcador de ' + p.name + ' colocado: map_x ' + fmt(c.map_x) + ', map_y ' + fmt(c.map_y) + '.');
    return true;
  }

  /* ---------------- Panel ---------------- */

  function aviso(texto, error) {
    const m = el('ed-mensaje');
    m.textContent = texto;
    m.classList.toggle('error', !!error);
  }

  function seleccionar(qr, conAviso) {
    estado.seleccionado = qr;
    refrescar();
    if (conAviso !== false && qr) {
      const p = lugar(qr);
      aviso(N.coordenadaValida(estado.coords[qr]) ? 'Arrastra el marcador de ' + p.name + ' para ajustarlo, o haz clic en el plano para moverlo.' : 'Haz clic en el plano para colocar el marcador de ' + p.name + '.');
    }
  }

  function mostrarSeleccion(tentativa) {
    const caja = el('ed-seleccion');
    const qr = estado.seleccionado;
    const p = qr && lugar(qr);
    if (!p) { caja.textContent = 'Ningún lugar seleccionado. Elige uno de la lista.'; return; }
    const c = tentativa !== undefined ? tentativa : estado.coords[qr];
    caja.replaceChildren();
    const titulo = document.createElement('strong');
    titulo.textContent = p.name;
    const det = document.createElement('span');
    det.className = 'qr';
    det.textContent = p.qr_code + ' · ' + p.zone + (p.floor === null ? '' : ' · planta ' + p.floor);
    const xy = document.createElement('span');
    xy.className = 'ed-xy';
    xy.textContent = N.coordenadaValida(c) ? 'map_x ' + fmt(c.map_x) + ' · map_y ' + fmt(c.map_y) : (tentativa === null ? 'fuera del plano' : 'sin coordenadas');
    caja.append(titulo, det, xy);
  }

  function pintarProgreso() {
    const pr = N.progreso(V.lugares(), estado.coords, V.vistasDatos());
    const cont = el('ed-progreso');
    cont.replaceChildren();
    const fila = (texto, a, t, actual) => {
      const d = document.createElement('div');
      d.className = 'ed-prog' + (actual ? ' actual' : '');
      const etiqueta = document.createElement('span');
      etiqueta.textContent = texto + ' · ' + a + '/' + t;
      const barra = document.createElement('span');
      barra.className = 'ed-barra';
      const relleno = document.createElement('span');
      relleno.style.width = (t ? (100 * a) / t : 0) + '%';
      barra.appendChild(relleno);
      d.append(etiqueta, barra);
      return d;
    };
    cont.appendChild(fila('Total', pr.asignados, pr.total, false));
    const v = vistaPlano();
    for (const [id, x] of Object.entries(pr.porVista)) cont.appendChild(fila(x.titulo, x.asignados, x.total, v && v.id === id));
    el('ed-exportar-sql').title = pr.completo ? 'Generar map_coordinates.sql' : 'Disponible al completar los ' + pr.total + ' lugares (faltan ' + (pr.total - pr.asignados) + ')';
  }

  function pintarLista() {
    const lista = el('ed-lista');
    lista.replaceChildren();
    const f = sinAcentos(estado.filtro.trim());
    for (const p of lugaresVista()) {
      if (f && !sinAcentos(p.name).includes(f) && !p.qr_code.includes(f)) continue;
      const c = estado.coords[p.qr_code];
      const li = document.createElement('li');
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.setAttribute('aria-pressed', String(p.qr_code === estado.seleccionado));
      const nombre = document.createElement('span');
      nombre.textContent = (N.coordenadaValida(c) ? '● ' : '○ ') + p.name;
      const det = document.createElement('span');
      det.className = 'qr';
      det.textContent = p.qr_code + ' · ' + (N.coordenadaValida(c) ? fmt(c.map_x) + ', ' + fmt(c.map_y) : 'sin coordenadas');
      btn.append(nombre, det);
      btn.addEventListener('click', () => seleccionar(p.qr_code));
      li.appendChild(btn);
      lista.appendChild(li);
    }
    if (!lista.children.length) {
      const li = document.createElement('li');
      li.className = 'nota';
      li.textContent = vistaPlano() ? 'Ningún lugar coincide con la búsqueda.' : 'El mapa general no tiene lugares: elige un plano.';
      lista.appendChild(li);
    }
  }

  function pintarEstadoBotones() {
    const sel = estado.seleccionado;
    el('ed-deshacer').disabled = estado.pila.length === 0;
    el('ed-eliminar').disabled = !sel || !estado.coords[sel];
    el('ed-restablecer').disabled = !sel || JSON.stringify(estado.coords[sel] || null) === JSON.stringify(estado.inicial[sel] || null);
    const general = !vistaPlano();
    el('modo-edicion').disabled = general;
    el('modo-edicion').title = general ? 'El mapa general es solo de navegación: elige un plano para editar' : 'Editar coordenadas de esta vista';
  }

  function refrescar() {
    document.body.classList.toggle('modo-edicion', estado.modo === 'edicion' && !!vistaPlano());
    el('modo-visualizacion').setAttribute('aria-pressed', String(estado.modo !== 'edicion'));
    el('modo-edicion').setAttribute('aria-pressed', String(estado.modo === 'edicion'));
    dibujarMarcadores();
    pintarProgreso();
    pintarLista();
    mostrarSeleccion();
    pintarEstadoBotones();
  }

  /* ---------------- Importación / exportación ---------------- */

  function descargar(nombre, contenido, tipo) {
    const url = URL.createObjectURL(new Blob([contenido], { type: tipo }));
    const a = document.createElement('a');
    a.href = url; a.download = nombre;
    document.body.appendChild(a); a.click(); a.remove();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  }

  const exportacionJSON = () => JSON.stringify(N.generarExportacion(V.lugares(), estado.coords, V.vistasDatos()), null, 2) + '\n';
  const exportacionSQL = () => N.generarSQL(V.lugares(), estado.coords, V.vistasDatos());

  function importarTexto(texto) {
    let datos;
    try { datos = JSON.parse(texto); } catch (err) { aviso('El archivo no es JSON válido: ' + err.message, true); return false; }
    const r = N.validarImportacion(datos, V.lugares(), V.vistasDatos());
    if (!r.ok) { aviso('Importación rechazada: ' + r.errores.slice(0, 4).join(' ') + (r.errores.length > 4 ? ' (+' + (r.errores.length - 4) + ' más)' : ''), true); return false; }
    aplicarTodo(r.coords, 'Borrador importado: ' + Object.keys(r.coords).length + ' lugares con coordenadas. Puedes deshacer la importación.');
    estado.inicial = copia(estado.coords);
    refrescar();
    return true;
  }

  /* ---------------- Controles ---------------- */

  el('modo-visualizacion').addEventListener('click', () => { estado.modo = 'visualizacion'; estado.arrastre = null; refrescar(); aviso(''); });
  el('modo-edicion').addEventListener('click', () => {
    if (!vistaPlano()) return;
    if (!viewBoxActual()) { aviso('El viewBox cargado no coincide con el congelado de esta vista: la edición está bloqueada.', true); return; }
    estado.modo = 'edicion';
    refrescar();
    aviso(estado.seleccionado ? '' : 'Selecciona un lugar de la lista y haz clic en el plano para colocar su marcador.');
  });
  el('chk-marcadores').addEventListener('change', (e) => { estado.mostrar = e.target.checked; refrescar(); });
  el('ed-buscar').addEventListener('input', (e) => { estado.filtro = e.target.value; pintarLista(); });
  el('ed-deshacer').addEventListener('click', deshacer);
  el('ed-eliminar').addEventListener('click', () => {
    const qr = estado.seleccionado;
    if (qr) aplicar(qr, null, 'Coordenadas de ' + lugar(qr).name + ' eliminadas.');
  });
  el('ed-restablecer').addEventListener('click', () => {
    const qr = estado.seleccionado;
    if (!qr) return;
    const v = estado.inicial[qr] || null;
    aplicar(qr, v, lugar(qr).name + (v ? ' vuelve a su valor inicial.' : ' vuelve a quedar sin coordenadas (valor inicial).'));
  });
  el('ed-exportar-json').addEventListener('click', () => { descargar('map_coordinates.json', exportacionJSON(), 'application/json'); aviso('Se generó map_coordinates.json (places.json no se modifica).'); });
  el('ed-importar-json').addEventListener('click', () => el('ed-archivo').click());
  el('ed-archivo').addEventListener('change', (e) => {
    const archivo = e.target.files && e.target.files[0];
    if (!archivo) return;
    archivo.text().then(importarTexto).finally(() => { e.target.value = ''; });
  });
  el('ed-exportar-sql').addEventListener('click', () => {
    const r = exportacionSQL();
    if (!r.ok) { aviso('El SQL requiere los ' + V.lugares().length + ' lugares con coordenadas. Faltan ' + r.faltantes.length + ': ' + r.faltantes.join(', ') + '.', true); return; }
    descargar('map_coordinates.sql', r.sql, 'text/plain');
    aviso('Se generó map_coordinates.sql para revisión. No se ejecuta contra Supabase.');
  });
  let confirmarReinicio = 0;
  el('ed-reiniciar').addEventListener('click', (e) => {
    const ahora = Date.now();
    if (ahora - confirmarReinicio > 4000) {
      confirmarReinicio = ahora;
      e.target.textContent = 'Confirmar vaciado';
      aviso('Pulsa «Confirmar vaciado» en los próximos 4 s para quitar todas las coordenadas del borrador (se puede deshacer).', true);
      setTimeout(() => { e.target.textContent = 'Vaciar borrador'; }, 4000);
      return;
    }
    confirmarReinicio = 0;
    e.target.textContent = 'Vaciar borrador';
    aplicarTodo({}, 'Borrador vaciado. Puedes deshacerlo con «Deshacer».');
  });

  /* ---------------- Registro en el visor ---------------- */

  const editor = {
    pointerDown: pointerDown,
    pointerMove: pointerMove,
    pointerUp: pointerUp,
    clicCorto: clicCorto,
    deshacer: deshacer,
    vistaAplicada: posicionarMarcadores,
    vistaCargada() {
      if (!estado.cargado && V.lugares().length) cargar();
      estado.seleccionado = null;
      estado.arrastre = null;
      if (!vistaPlano()) estado.modo = 'visualizacion';
      refrescar();
      aviso('');
    }
  };

  // Acceso para pruebas en el navegador (lectura y generación, sin descargas).
  window.UPIIT_EDITOR = {
    estado: () => copia({ modo: estado.modo, coords: estado.coords, seleccionado: estado.seleccionado, pila: estado.pila.length, mostrar: estado.mostrar }),
    exportacionJSON: exportacionJSON,
    exportacionSQL: exportacionSQL,
    importarTexto: importarTexto,
    seleccionar: (qr) => seleccionar(qr),
    clave: CLAVE
  };

  V.registrarEditor(editor);
})();
