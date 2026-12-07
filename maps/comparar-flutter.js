// Comparación píxel a píxel de los SVG originales y los derivados para Flutter.
const VISTAS = ['campus_general', 'planta_baja', 'planta_alta', 'exterior', 'patio_maniobras'];
const ESCALA = 2;
function cargar(src) {
  return new Promise((ok, mal) => { const img = new Image(); img.onload = () => ok(img); img.onerror = () => mal(new Error('No se pudo cargar ' + src)); img.src = src + '?t=' + Date.now(); });
}
function dibujar(img, w, h) {
  const c = document.createElement('canvas'); c.width = w; c.height = h;
  const g = c.getContext('2d'); g.fillStyle = '#fff'; g.fillRect(0, 0, w, h); g.drawImage(img, 0, 0, w, h);
  return c;
}
async function comparar(id) {
  const [a, b] = await Promise.all([cargar('svg/' + id + '.svg'), cargar('flutter/svg/' + id + '.svg')]);
  const w = a.naturalWidth * ESCALA, h = a.naturalHeight * ESCALA;
  if (b.naturalWidth !== a.naturalWidth || b.naturalHeight !== a.naturalHeight) throw new Error(id + ': tamaño distinto');
  const ca = dibujar(a, w, h), cb = dibujar(b, w, h);
  const da = ca.getContext('2d').getImageData(0, 0, w, h).data, db = cb.getContext('2d').getImageData(0, 0, w, h).data;
  const cd = document.createElement('canvas'); cd.width = w; cd.height = h;
  const gd = cd.getContext('2d'); const out = gd.createImageData(w, h);
  let distintos = 0, notables = 0, max = 0, x0 = Infinity, y0 = Infinity, x1 = -1, y1 = -1;
  for (let i = 0; i < da.length; i += 4) {
    const d = Math.max(Math.abs(da[i] - db[i]), Math.abs(da[i + 1] - db[i + 1]), Math.abs(da[i + 2] - db[i + 2]));
    if (d > max) max = d;
    const gris = 255 - Math.round((255 - (da[i] + da[i + 1] + da[i + 2]) / 3) * 0.25);
    let r = gris, g = gris, bl = gris;
    if (d > 8) {
      distintos++; const p = i / 4, x = p % w, y = (p - x) / w;
      if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y;
      if (d > 64) { notables++; r = 220; g = 0; bl = 0; } else { r = 255; g = 150; bl = 0; }
    }
    out.data[i] = r; out.data[i + 1] = g; out.data[i + 2] = bl; out.data[i + 3] = 255;
  }
  gd.putImageData(out, 0, 0);
  const total = w * h;
  const zona = distintos ? `${(x0 / ESCALA).toFixed(1)},${(y0 / ESCALA).toFixed(1)} – ${((x1 + 1) / ESCALA).toFixed(1)},${((y1 + 1) / ESCALA).toFixed(1)}` : '—';
  const r = { id, w, h, distintos, pctDistintos: +(100 * distintos / total).toFixed(4), notables, pctNotables: +(100 * notables / total).toFixed(4), max, zona };
  const sec = document.createElement('section'); sec.className = 'vista';
  sec.innerHTML = `<h2>${id}</h2><div class="fila"></div>`;
  const fila = sec.querySelector('.fila');
  for (const [c, t] of [[ca, 'Original'], [cb, 'Derivado para Flutter'], [cd, 'Diferencias']]) {
    const f = document.createElement('figure'); f.appendChild(c);
    const cap = document.createElement('figcaption'); cap.textContent = t; f.appendChild(cap); fila.appendChild(f);
  }
  document.getElementById('vistas').appendChild(sec);
  const tr = document.createElement('tr');
  tr.innerHTML = `<td>${id}</td><td>${w}×${h}</td><td>${distintos}</td><td>${r.pctDistintos}</td><td>${notables}</td><td class="${notables ? 'aviso' : 'ok'}">${r.pctNotables}</td><td>${max}</td><td>${zona}</td>`;
  document.querySelector('#tabla tbody').appendChild(tr);
  return r;
}
window.resultadosComparacion = (async () => {
  const res = [];
  for (const id of VISTAS) res.push(await comparar(id));
  return res;
})();
