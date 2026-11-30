const brief = $('Load Brief').item.json.brief || {};
const p = brief.portfolio || {};
const rows = [['⛔ Проєкти стоять', p.blocked], ['💰 Субпідрядник блокує роботу', p.sub_blocked], ['🔴 Прострочені акти', p.acts_overdue], ['🟡 ПМ передав питання власнику', p.pm_escalations], ['💰 Клієнт не оплатив виконане', p.client_unpaid], ['🔴 ETC_прогноз більший за ETC_факт', p.etc_red], ['🔴 Рентабельність прогнозу нижче плану', p.rent_below], ['🔴 Немає прогнозу ПМа', p.no_forecast], ['❓ Немає звіту за минулий закритий тиждень', p.no_report], ['🟡 Акти в найближчі 7 днів', p.acts_soon]];
const lines = ['• Проєктів у роботі: ' + (brief.projects_total == null ? '—' : brief.projects_total)];
rows.filter(function (r) { return Number(r[1]) > 0; }).forEach(function (r) { lines.push('• ' + r[0] + ': ' + r[1]); });
const block = '📊 <b>Стан портфеля</b>\n' + lines.join('\n');
const esc = function (s) { return String(s == null ? '' : s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;'); };
const MINUS = String.fromCharCode(8722);
const money = function (v) { const n = Math.round(Number(v)); return (n < 0 ? MINUS : '+') + String(Math.abs(n)).replace(/\B(?=(\d{3})+(?!\d))/g, ' '); };
const FLAG = { blocker: 'блокер', sub_blocked: 'субпідрядник', etc_red: 'ETC', rent_below: 'рентабельність', client_unpaid: 'не оплачено' };
const dev = Array.isArray(brief.deviations) ? brief.deviations : [];
const devBlock = function (withFlags) {
  const ls = dev.map(function (d) {
    const id = esc(d.project_id);
    if (d.group === 'in_plan') return '🟢 ' + id + ' · в межах плану';
    if (d.group === 'no_forecast') return '🔴 ' + id + ' · без прогнозу';
    const dn = Math.round(Number(d.profit_diff));
    const parts = [(d.profit_diff !== null && d.profit_diff !== undefined && dn >= 0 ? '🟢 ' : '🔴 ') + id];
    if (d.profit_diff !== null && d.profit_diff !== undefined) parts.push('різниця ' + money(d.profit_diff) + ' грн');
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
  if (!rwList.length) return '';
  const ls = rwList.map(function (r) {
    return '🔴 ' + esc(r.project_id) + ' · стадія ' + esc(r.stage) + '\n• Готовність: було ' + fmtN(r.ready_before) + '%, зараз ' + fmtN(r.ready_now) + '%\n• Години після повернення: ' + fmtN(r.hours_after) + '\n• Вартість: ' + String(Math.round(Number(r.cost_uah))).replace(/\B(?=(\d{3})+(?!\d))/g, ' ') + ' грн\n• Хто платить: ' + (PAYER[r.payer] || PAYER.undetermined);
  });
  return '🔁 <b>Rework</b> (стадія була 100%, пізніший звіт нижче)\n' + ls.join('\n\n');
};
const joinB = function (a, b) { return [a, b].filter(Boolean).join('\n\n'); };
const marker = '<b>План дій на день</b>';
let text = String($json.text || '');
const build = function (dv) { return text.indexOf(marker) >= 0 ? text.replace(marker, block + (dv ? '\n\n' + dv : '') + '\n\n' + marker) : text; };
let next = build(joinB(devBlock(true), reworkBlock()));
let withDev = dev.length > 0;
if (next.length > 4000) { next = build(joinB(devBlock(false), reworkBlock())); }
if (next.length > 4000) { next = build(reworkBlock()); withDev = false; }
if (next.length > 4000) { next = build(''); withDev = false; }
if (next.length > 4000) { next = text.indexOf(marker) >= 0 ? text.replace(marker, block + '\n\n' + marker) : text; withDev = false; }
if (next.length <= 4000) text = next;
return { json: Object.assign({}, $json, { text: text, portfolio_block: next.length <= 4000, rework_block: rwList.length > 0 && next.indexOf('Rework') >= 0, deviations_block: withDev && next.length <= 4000 }) };
