const brief = $('Load Brief').item.json.brief || {};
const pf = brief.pf || null;
const esc = function (s) { return String(s == null ? '' : s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;'); };
const MINUS = String.fromCharCode(8722);
const sp = function (n) { return String(Math.abs(Math.round(Number(n)))).replace(/\B(?=(\d{3})+(?!\d))/g, ' '); };
const money = function (n) { return (Number(n) < 0 ? MINUS : '') + sp(n); };
const sgn = function (n) { return (Number(n) < 0 ? '🔴 ' + MINUS : '🟢 +') + sp(n); };
const pc = function (v) { return String(Math.round(Number(v) * 10) / 10).replace('.', ','); };
const sgp = function (v) { const r = Math.round(Number(v) * 10) / 10; return (r < 0 ? '🔴 ' + MINUS : '🟢 +') + pc(Math.abs(r)); };
const dm = function (s) { const m = String(s).slice(0, 10).split('-'); return m.length === 3 ? m[2] + '.' + m[1] : String(s); };
const dmy = function (s) { const m = String(s).slice(0, 10).split('-'); return m.length === 3 ? m[2] + '.' + m[1] + '.' + m[0] : String(s); };
const plural = function (n, a, b, c) { const k = n % 100; const d = n % 10; return (k > 10 && k < 20) ? c : d === 1 ? a : (d >= 2 && d <= 4) ? b : c; };
const reports = function () {
  const rd = brief.report_dates; if (!rd) return '';
  const ls = [];
  (rd.groups || []).forEach(function (g) {
    const ps = g.projects || [];
    ls.push('• Останній звіт від ' + dm(g.week_start) + ': ' + ps.length + ' ' + plural(ps.length, 'проєкт', 'проєкти', 'проєктів') + (ps.length <= 3 ? ' (' + ps.map(esc).join(', ') + ')' : ''));
  });
  if ((rd.none || []).length) ls.push('• Звітів немає: ' + rd.none.map(esc).join(', '));
  const lw = rd.last_closed_week;
  if (lw) ls.push('• За тиждень ' + dm(lw.start) + '–' + dm(lw.end) + ': ' + lw.reported + ' з ' + lw.total);
  return '<b>Звіти ПМів</b>\n' + ls.join('\n');
};
const rentBlock = function (title, sub, r) {
  if (!r) return '';
  return '<b>' + title + '</b>\n<i>' + sub + '</i>\n• Прогноз: ' + pc(r.forecast_pct) + '%\n• План проєктів: ' + pc(r.plan_pct) + '%\n• Ціль бюро: ' + pc(r.target_pct) + '%\n• Різниця з планом проєктів: ' + sgp(r.diff_pp) + ' п.п.\n• Різниця з ціллю бюро: ' + sgp(r.diff_target_pp) + ' п.п.';
};
const portfolioBlock = function () {
  if (!pf) return '';
  const nf = pf.no_forecast || [];
  const proj = '<b>Проєкти</b>\n• Прогноз нижче плану: ' + pf.below.n + ', разом ' + sgn(pf.below.sum) + ' грн\n• Прогноз не нижче плану: ' + pf.above.n + ', разом ' + sgn(pf.above.sum) + ' грн' + (nf.length ? '\n• Без прогнозу: ' + nf.map(esc).join(', ') : '');
  const profit = '<b>Прибуток</b>\n• План: ' + sp(pf.profit_plan) + ' грн\n• Прогноз: ' + sp(pf.profit_forecast) + ' грн\n• Різниця: ' + sgn(pf.profit_diff) + ' грн';
  return '📊 <b>Стан портфеля</b>\n\n' + [profit, proj, rentBlock('Рентабельність від контракту', 'прибуток ÷ ціна контракту', pf.rent_contract), rentBlock('Рентабельність від собівартості', 'прибуток ÷ собівартість', pf.rent_cost)].filter(Boolean).join('\n\n');
};
const FLAG = { blocker: 'блокер', sub_blocked: 'субпідрядник', etc_red: 'ETC', rent_below: 'рентабельність', client_unpaid: 'не оплачено' };
const dev = Array.isArray(brief.deviations) ? brief.deviations : [];
const devBlock = function (withFlags) {
  const ls = dev.map(function (d) {
    const id = esc(d.project_id);
    if (d.group === 'in_plan') return '🟢 ' + id + ' · в межах плану';
    if (d.group === 'no_forecast') return '🔴 ' + id + ' · без прогнозу';
    const dn = Math.round(Number(d.profit_diff));
    const parts = [(d.profit_diff !== null && d.profit_diff !== undefined && dn >= 0 ? '🟢 ' : '🔴 ') + id];
    if (d.profit_diff !== null && d.profit_diff !== undefined) parts.push('різниця ' + (dn < 0 ? MINUS : '+') + sp(dn) + ' грн');
    if (Number(d.overdue_acts) > 0) parts.push('акт прострочено ' + d.overdue_days + ' дн.');
    const fl = (Array.isArray(d.flags) ? d.flags : []).map(function (f) { return FLAG[f]; }).filter(Boolean);
    if (withFlags && fl.length) parts.push(fl.join(', '));
    return parts.join(' · ');
  });
  return ls.length ? '📋 <b>Усі проєкти</b> (різниця прибутку з планом)\n' + ls.join('\n') : '';
};
const PAYER = { customer: 'Оплачує замовник', owner_funded: 'За гроші власника', undetermined: 'Ще не звірено' };
const fmtN = function (v) { return String(Math.round(Number(v) * 10) / 10).replace('.', ','); };
const rwList = Array.isArray(brief.rework) ? brief.rework : [];
const reworkBlock = function () {
  if (!rwList.length) return '🔁 <b>Rework</b>\n• Стадій у переробці: 0';
  const ls = rwList.map(function (r) {
    return '🔴 ' + esc(r.project_id) + ' · стадія ' + esc(r.stage) + '\n• Готовність: було ' + fmtN(r.ready_before) + '%, зараз ' + fmtN(r.ready_now) + '%\n• Години після повернення: ' + fmtN(r.hours_after) + '\n• Вартість: ' + sp(r.cost_uah) + ' грн\n• Хто платить: ' + (PAYER[r.payer] || PAYER.undetermined);
  });
  return '🔁 <b>Rework</b> (стадія була 100%, пізніший звіт нижче)\n' + ls.join('\n\n');
};
const joinB = function () { return Array.prototype.slice.call(arguments).filter(Boolean).join('\n\n'); };
const marker = '<b>План дій на день</b>';
let text = String($json.text || '');
const build = function (mid) { return text.indexOf(marker) >= 0 ? text.replace(marker, mid + '\n\n' + marker) : text; };
const stages = [
  function () { return joinB(reports(), portfolioBlock(), reworkBlock(), devBlock(true)); },
  function () { return joinB(reports(), portfolioBlock(), reworkBlock(), devBlock(false)); },
  function () { return joinB(portfolioBlock(), reworkBlock(), devBlock(false)); },
  function () { return joinB(portfolioBlock(), reworkBlock()); },
  function () { return portfolioBlock(); }
];
let next = text; let used = -1;
for (let i = 0; i < stages.length; i += 1) { next = build(stages[i]()); used = i; if (next.length <= 4000) break; }
const ok = next.length <= 4000;
if (ok) text = next;
return { json: Object.assign({}, $json, { text: text, portfolio_block: ok, rework_block: ok && used <= 3, deviations_block: ok && used <= 2 }) };
