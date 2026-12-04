// Форматування лише відображає значення зі шлюзу (формули й кольори — в SQL, п. 31, 53).
const NBSP = ' ';
const MINUS = '−';

export function num(v, { min = 0, max = 0, sign = false } = {}) {
  if (v === null || v === undefined || typeof v !== 'number' || !isFinite(v)) return '—';
  const abs = Math.abs(v);
  const rounded = Number(abs.toFixed(max));
  let s = abs.toFixed(max);
  if (max > min) {
    s = s.replace(/0+$/, '');
    const dec = (s.split('.')[1] || '').length;
    if (dec < min) s = abs.toFixed(min);
    s = s.replace(/\.$/, '');
  }
  const [i, f] = s.split('.');
  const ip = i.replace(/\B(?=(\d{3})+(?!\d))/g, NBSP);
  const body = f ? ip + ',' + f : ip;
  if (v < 0 && rounded !== 0) return MINUS + body;
  if (sign && rounded !== 0) return '+' + body;
  return body;
}

// Значення за одиницею клітинки контракту (§1.2). scale: 'mln' | 'k' — подання сум (рядки з підписом «млн», «тис. грн»).
export function unitValue(v, unit, { sign = false, scale = null } = {}) {
  if (v === null || v === undefined) return '—';
  switch (unit) {
    case 'pcs': return num(v, { sign });
    case 'hours': return num(v, { max: 1, sign });
    case 'uah':
      if (scale === 'mln') return num(v / 1e6, { min: 2, max: 2, sign });
      if (scale === 'k') return num(v / 1e3, { min: 1, max: 1, sign });
      return num(v, { sign });
    case 'pct': return num(v, { max: 1, sign }) + '%';
    case 'pp': return num(v, { max: 1, sign }) + NBSP + 'п.п.';
    case 'index': return num(v, { min: 2, max: 2, sign });
    case 'days': return num(v, { sign }) + NBSP + 'дн';
    default: return num(v, { max: 2, sign });
  }
}

const TONE = { green: 't-green', red: 't-red', neutral: 't-neutral' };
export function toneClass(t) { return TONE[t] || 't-neutral'; }

export function isoDate(v) {
  if (!v) return '—';
  const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(String(v));
  return m ? `${m[3]}.${m[2]}.${m[1]}` : '—';
}
export function shortDate(v) {
  if (!v) return '—';
  const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(String(v));
  return m ? `${m[3]}.${m[2]}` : '—';
}
export function dateTime(v) {
  if (!v) return '—';
  const d = new Date(v);
  if (isNaN(d.getTime())) return '—';
  const parts = new Intl.DateTimeFormat('uk-UA', {
    timeZone: 'Europe/Kyiv', day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit', hour12: false,
  }).formatToParts(d).reduce((a, p) => { a[p.type] = p.value; return a; }, {});
  return `${parts.day}.${parts.month}.${parts.year} ${parts.hour}:${parts.minute}`;
}
