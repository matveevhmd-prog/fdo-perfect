// Статичні перевірки п. 57, 52, 15: жодних захардкоджених чисел/даних, емодзі, yellow у коді продукту (miniapp/js, css).
const fs = require('fs');
const path = require('path');
const ROOT = path.resolve(__dirname, '..');
const EMOJI = /[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B50}\u{2B55}\u{FE0F}]/u;
const files = [];
(function walk(d) {
  for (const f of fs.readdirSync(d)) {
    const p = path.join(d, f);
    if (fs.statSync(p).isDirectory()) { if (f !== 'tests' && f !== 'design') walk(p); } else if (/\.(js|css|html)$/.test(f)) files.push(p);
  }
})(ROOT);
const bad = [];
for (const p of files) {
  const rel = path.relative(ROOT, p);
  const lines = fs.readFileSync(p, 'utf8').split('\n');
  lines.forEach((line0, i) => {
    let line = line0;
    const at = `${rel}:${i + 1}`;
    if (EMOJI.test(line)) bad.push(`${at}: емодзі`);
    if (/yellow|amber|#f[a-f0-9]{5}/i.test(line) && !/Пр[Ії]/.test(line) && /\.(js|css)$/.test(p) && /yellow|amber/i.test(line)) bad.push(`${at}: yellow/amber`);
    if (!rel.endsWith('.js') || rel.endsWith('icons.js') || rel.endsWith('dict.js')) return;
    if (/^\s*\/\//.test(line)) return;
    line = line.replace(/\s\/\/.*$/, '');
    // рядкові літерали з цифрами (дані) — заборонено; дозволені індекси, 0/1/2 і шаблонні підстановки
    const strs = line.match(/'[^'\\]*(?:\\.[^'\\]*)*'|`[^`]*`/g) || [];
    for (const s of strs) {
      const body = s.replace(/\$\{[^}]*\}/g, '');
      if (/\d/.test(body) && !/^'(\d{4}|#\/|\^|[\w-]+)'$/.test(s) && !/https:\/\//.test(s) && !/\\d|\\w|\\s|\[/.test(s) && !/schema|miniapp\/1|padStart|toFixed|0'|Europe|uk-UA|numeric/.test(line + s)) bad.push(`${at}: число в рядку ${s.slice(0, 60)}`);
    }
    // числові літерали ≥ 2 цифр поза регулярками/форматуванням
    const code = line.replace(/\/.*?\/[gimu]*|'[^']*'|`[^`]*`/g, '');
    const m = code.match(/(?<![\w.])\d{2,}(?:\.\d+)?(?![\w])/g);
    if (m && !/slice|substring|padStart|width|height|viewBox|fixed|max:|min:|timeout/.test(line)) bad.push(`${at}: числовий літерал ${m.join(',')}`);
  });
}
if (bad.length) { console.error('lint: ' + bad.length + ' зауважень\n' + bad.join('\n')); process.exit(1); }
console.log('lint: 0 зауважень у ' + files.length + ' файлах');
