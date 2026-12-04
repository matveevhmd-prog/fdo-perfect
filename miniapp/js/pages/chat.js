import { h } from '../dom.js';
import { D } from '../dict.js';
import { icon, SIZE } from '../icons.js';
import { isoDate, toneClass } from '../fmt.js';
import { pageHead, section } from '../ui.js';
import { tg } from '../theme.js';
import { botUsername } from '../api.js';

const C = D.chat;

// Питання надсилаються в бот (рішення власника 04.12.2026, п. 58): у Mini App — закріплений список і приклад відповіді,
// без виклику вебхука чату (правило 14). Тап відкриває чат з ботом.
function openBot() {
  const w = tg();
  const bot = botUsername();
  if (!w || !bot) return;
  if (w.openTelegramLink) w.openTelegramLink(`https://t.me/${bot}`);
  if (w.close) w.close();
}

export function renderChat(env) {
  const d = env.data;
  const out = [pageHead(C.title, d.as_of || env.as_of)];
  const ex = d.example;
  if (ex) {
    out.push(section(null, null,
      h('div', { class: 'item' },
        h('b', { class: 'qtext' }, ex.question),
        ex.as_of ? h('div', { class: 'note tight' }, `${D.stateAsOf} ${isoDate(ex.as_of)}`) : null,
        h('div', { class: 'lab' }, C.insight), lines(ex.insight),
        h('div', { class: 'lab' }, C.impact), lines(ex.impact),
        ex.action ? [h('div', { class: 'lab' }, C.action), h('div', { class: 'lines' }, h('span', { class: toneClass(ex.action.color) }, ex.action.text || ex.action))] : null)));
  }
  if (Array.isArray(d.questions)) {
    out.push(section(C.questions, C.questionsSub, d.questions.map((q) =>
      h('button', { class: 'q', type: 'button', onclick: openBot }, h('span', { class: 'n' }, String(q.n)), h('span', null, q.text)))));
  }
  const inp = d.input || {};
  out.push(h('button', { class: 'input', type: 'button', onclick: openBot, 'aria-label': C.message },
    inp.attach_screen ? icon('clip', SIZE.input) : null,
    h('span', { class: 'grow' }, C.message),
    inp.voice ? icon('mic', SIZE.input) : null));
  return out;
}

function lines(arr) {
  return h('div', { class: 'lines' }, (arr || []).map((l) => h('span', { class: toneClass(l.color) }, typeof l === 'string' ? l : l.text)));
}
