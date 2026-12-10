// Decodificador independiente de matrices QR (versiones 1 a 6), sin
// dependencias. Comprueba que una matriz generada contiene exactamente el
// texto esperado: lee la información de formato (BCH), quita la máscara, extrae
// los codewords en zigzag, desentrelaza los bloques, verifica Reed-Solomon
// (síndromes nulos) y lee los segmentos en modo byte.
// No analiza imágenes: trabaja sobre la matriz de módulos ya conocida.

const NIVELES = { 1: 'L', 0: 'M', 3: 'Q', 2: 'H' }; // bits de formato → nivel
const TOTAL = [0, 26, 44, 70, 100, 134, 172];
// [codewords de corrección por bloque, ...grupos [bloques, datos por bloque]]
const BLOQUES = {
  1: { L: [7, [1, 19]], M: [10, [1, 16]], Q: [13, [1, 13]], H: [17, [1, 9]] },
  2: { L: [10, [1, 34]], M: [16, [1, 28]], Q: [22, [1, 22]], H: [28, [1, 16]] },
  3: { L: [15, [1, 55]], M: [26, [1, 44]], Q: [18, [2, 17]], H: [22, [2, 13]] },
  4: { L: [20, [1, 80]], M: [18, [2, 32]], Q: [26, [2, 24]], H: [16, [4, 9]] },
  5: { L: [26, [1, 108]], M: [24, [2, 43]], Q: [18, [2, 15], [2, 16]], H: [22, [2, 11], [2, 12]] },
  6: { L: [18, [2, 68]], M: [16, [4, 27]], Q: [24, [4, 19]], H: [28, [4, 15]] },
};
const ALINEACION = { 1: [], 2: [6, 18], 3: [6, 22], 4: [6, 26], 5: [6, 30], 6: [6, 34] };

const MASCARAS = [
  (r, c) => (r + c) % 2 === 0,
  (r) => r % 2 === 0,
  (r, c) => c % 3 === 0,
  (r, c) => (r + c) % 3 === 0,
  (r, c) => (Math.floor(r / 2) + Math.floor(c / 3)) % 2 === 0,
  (r, c) => ((r * c) % 2) + ((r * c) % 3) === 0,
  (r, c) => (((r * c) % 2) + ((r * c) % 3)) % 2 === 0,
  (r, c) => (((r + c) % 2) + ((r * c) % 3)) % 2 === 0,
];

// GF(256) con polinomio primitivo 0x11d.
const EXP = new Array(512);
const LOG = new Array(256);
{
  let x = 1;
  for (let i = 0; i < 255; i++) {
    EXP[i] = x;
    LOG[x] = i;
    x <<= 1;
    if (x & 0x100) x ^= 0x11d;
  }
  for (let i = 255; i < 512; i++) EXP[i] = EXP[i - 255];
}
const mul = (a, b) => (a === 0 || b === 0 ? 0 : EXP[LOG[a] + LOG[b]]);

/** Palabra de formato de 15 bits para (bits de nivel, máscara). */
export function palabraFormato(bitsNivel, mascara) {
  const datos = (bitsNivel << 3) | mascara;
  let v = datos << 10;
  for (let i = 14; i >= 10; i--) if (v & (1 << i)) v ^= 0x537 << (i - 10);
  return ((datos << 10) | v) ^ 0x5412;
}

function esFuncion(v, n) {
  const f = Array.from({ length: n }, () => new Array(n).fill(false));
  const marcar = (r0, c0, alto, ancho) => {
    for (let r = r0; r < r0 + alto; r++) for (let c = c0; c < c0 + ancho; c++) {
      if (r >= 0 && r < n && c >= 0 && c < n) f[r][c] = true;
    }
  };
  marcar(0, 0, 9, 9); // buscador superior izquierdo + separadores + formato
  marcar(0, n - 8, 9, 8); // superior derecho + formato
  marcar(n - 8, 0, 8, 9); // inferior izquierdo + formato
  for (let i = 0; i < n; i++) { f[6][i] = true; f[i][6] = true; } // temporización
  const centros = ALINEACION[v];
  for (const r of centros) for (const c of centros) {
    const solapa = (r < 9 && c < 9) || (r < 9 && c > n - 9) || (r > n - 9 && c < 9);
    if (!solapa) marcar(r - 2, c - 2, 5, 5);
  }
  return f;
}

/**
 * Decodifica [filas] (cadenas de '0'/'1'). Devuelve
 * { texto, version, nivel, mascara } o lanza un Error.
 */
export function decodificarMatriz(filas) {
  const n = filas.length;
  const v = (n - 17) / 4;
  if (!Number.isInteger(v) || v < 1 || v > 6) throw new Error(`Tamaño no admitido: ${n}`);
  if (filas.some((f) => f.length !== n)) throw new Error('Matriz no cuadrada');
  const m = filas.map((f) => [...f].map((ch) => ch === '1'));

  // Formato (copia junto al buscador superior izquierdo, orden de ZXing).
  const bit = (r, c) => (m[r][c] ? 1 : 0);
  let leido = 0;
  for (let i = 0; i < 6; i++) leido = (leido << 1) | bit(8, i);
  leido = (leido << 1) | bit(8, 7);
  leido = (leido << 1) | bit(8, 8);
  leido = (leido << 1) | bit(7, 8);
  for (let j = 5; j >= 0; j--) leido = (leido << 1) | bit(j, 8);
  let formato = null;
  for (let bitsNivel = 0; bitsNivel < 4; bitsNivel++) for (let mascara = 0; mascara < 8; mascara++) {
    if (palabraFormato(bitsNivel, mascara) === leido) formato = { nivel: NIVELES[bitsNivel], mascara };
  }
  if (!formato) throw new Error(`Información de formato inválida (${leido.toString(2)})`);
  if (!m[4 * v + 9][8]) throw new Error('Falta el módulo oscuro fijo');

  // Codewords en zigzag.
  const funcion = esFuncion(v, n);
  const mascara = MASCARAS[formato.mascara];
  const bits = [];
  let subiendo = true;
  for (let c = n - 1; c > 0; c -= 2) {
    if (c === 6) c--;
    for (let k = 0; k < n; k++) {
      const r = subiendo ? n - 1 - k : k;
      for (const cc of [c, c - 1]) {
        if (funcion[r][cc]) continue;
        bits.push((m[r][cc] !== mascara(r, cc)) ? 1 : 0);
      }
    }
    subiendo = !subiendo;
  }
  const total = TOTAL[v];
  const palabras = [];
  for (let i = 0; i < total; i++) {
    let b = 0;
    for (let j = 0; j < 8; j++) b = (b << 1) | bits[i * 8 + j];
    palabras.push(b);
  }

  // Desentrelazado y verificación Reed-Solomon.
  const [ec, ...grupos] = BLOQUES[v][formato.nivel];
  const tamanos = grupos.flatMap(([cuantos, datos]) => new Array(cuantos).fill(datos));
  const bloques = tamanos.map(() => []);
  let p = 0;
  for (let i = 0; i < Math.max(...tamanos); i++) {
    tamanos.forEach((t, b) => { if (i < t) bloques[b].push(palabras[p++]); });
  }
  for (let i = 0; i < ec; i++) bloques.forEach((bl) => bl.push(palabras[p++]));
  if (p !== total) throw new Error('Recuento de codewords incoherente');
  for (const bl of bloques) {
    for (let j = 0; j < ec; j++) {
      let s = 0;
      for (const w of bl) s = mul(s, EXP[j]) ^ w;
      if (s !== 0) throw new Error('Reed-Solomon: síndrome no nulo');
    }
  }
  const datos = bloques.flatMap((bl, b) => bl.slice(0, tamanos[b]));

  // Segmentos (modo byte; terminador 0000).
  const flujo = datos.flatMap((w) => Array.from({ length: 8 }, (_, j) => (w >> (7 - j)) & 1));
  let q = 0;
  const leer = (k) => { let x = 0; for (let i = 0; i < k; i++) x = (x << 1) | (flujo[q++] ?? 0); return x; };
  const bytes = [];
  while (q + 4 <= flujo.length) {
    const modo = leer(4);
    if (modo === 0) break;
    if (modo !== 4) throw new Error(`Modo no admitido por el verificador: ${modo}`);
    const cuenta = leer(8);
    for (let i = 0; i < cuenta; i++) bytes.push(leer(8));
  }
  const texto = new TextDecoder('utf-8', { fatal: true }).decode(Uint8Array.from(bytes));
  return { texto, version: v, ...formato };
}
