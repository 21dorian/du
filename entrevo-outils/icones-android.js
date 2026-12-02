// Génère les icônes Android (adaptatives + carrées + rondes) des applis Entrevo Pro et Caisse à partir du logo anneau.
// Usage : node entrevo-outils/icones-android.js   (nécessite Playwright). Écrit dans entrevo-*-native/native/res/.
const { chromium } = require('playwright'); const fs = require('fs'), path = require('path');
const APPS = {
  pro: { dir: 'entrevo-pro-native', bg: '#17112F', track: '#2D2160', arc: '#7C63FF', dot: '#2EE6A6' },
  caisse: { dir: 'entrevo-caisse-native', bg: '#5B3DF5', track: 'rgba(255,255,255,.28)', arc: '#FFFFFF', dot: '#2EE6A6' },
};
const SIZES = { mdpi: 48, hdpi: 72, xhdpi: 96, xxhdpi: 144, xxxhdpi: 192 };
// Anneau du logo (repère 28 × 28) centré dans un carré de 108 (zone sûre des icônes adaptatives : disque de 66).
const ring = (a, scale) => { const k = scale, o = 54 - 14 * k; return `<g transform="translate(${o} ${o}) scale(${k})">
  <circle cx="14" cy="14" r="10.5" fill="none" stroke="${a.track}" stroke-width="5"/>
  <path d="M14 3.5a10.5 10.5 0 0 1 10.2 13" fill="none" stroke="${a.arc}" stroke-width="5" stroke-linecap="round"/>
  <circle cx="24.2" cy="16.5" r="2.5" fill="${a.dot}"/></g>`; };
const svg = (a, kind) => {
  const bg = kind === 'fg' ? '' : kind === 'round' ? `<circle cx="54" cy="54" r="54" fill="${a.bg}"/>` : `<rect width="108" height="108" rx="22" fill="${a.bg}"/>`;
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 108 108" width="100%" height="100%">${bg}${ring(a, kind === 'fg' ? 2.1 : 2.5)}</svg>`;
};
(async () => {
  const br = await chromium.launch(); const p = await br.newPage();
  for (const [name, a] of Object.entries(APPS)) {
    for (const [d, px] of Object.entries(SIZES)) {
      const out = path.join(__dirname, '..', a.dir, 'native', 'res', 'mipmap-' + d); fs.mkdirSync(out, { recursive: true });
      for (const [file, kind, size] of [['ic_launcher.png', 'square', px], ['ic_launcher_round.png', 'round', px], ['ic_launcher_foreground.png', 'fg', Math.round(px * 108 / 48)]]) {
        await p.setViewportSize({ width: size, height: size });
        await p.setContent(`<html><body style="margin:0;background:transparent">${svg(a, kind)}</body></html>`);
        await p.screenshot({ path: path.join(out, file), omitBackground: true, clip: { x: 0, y: 0, width: size, height: size } });
      }
    }
    console.log(name + ' : icônes écrites dans ' + a.dir + '/native/res');
  }
  await br.close();
})();
