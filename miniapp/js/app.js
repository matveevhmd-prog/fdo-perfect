import { h, clear } from './dom.js';
import { D } from './dict.js';
import { icon, SIZE } from './icons.js';
import { initTheme, tg } from './theme.js';
import { getPage, ApiError } from './api.js';
import { stateBox } from './ui.js';
import { renderPortfolio } from './pages/portfolio.js';
import { renderProject } from './pages/project.js';
import { renderKoshtorys } from './pages/koshtorys.js';
import { renderBrief } from './pages/brief.js';
import { renderChat } from './pages/chat.js';
import { renderProjects } from './pages/projects.js';
import { renderRaci } from './pages/raci.js';
import { renderEvmPortfolio } from './pages/evm.js';

const app = document.getElementById('app');
const nav = document.getElementById('nav');
let role = null; // з конверта шлюзу; до першої відповіді панель мінімальна (без «Брифінгу»)

const ROUTES = {
  portfolio: { page: 'portfolio', render: renderPortfolio, tab: 'portfolio' },
  projects: { page: 'portfolio', render: renderProjects, tab: 'projects' },
  project: { page: 'project', render: renderProject, tab: 'projects', needsId: true, back: true },
  koshtorys: { page: 'koshtorys', render: renderKoshtorys, tab: 'projects', needsId: true, back: true },
  raci: { page: 'raci', render: renderRaci, tab: 'projects', needsId: true, back: true },
  evm: { page: 'evm_portfolio', render: renderEvmPortfolio, tab: 'portfolio', back: true },
  brief: { page: 'brief', render: renderBrief, tab: 'brief' },
  chat: { page: 'chat', render: renderChat, tab: 'chat' },
};

function parse() {
  const m = /^#\/([a-z]+)(?:\/([^/?]+))?/.exec(location.hash || '');
  const name = m && ROUTES[m[1]] ? m[1] : null;
  if (name) return { name, id: m[2] ? decodeURIComponent(m[2]) : null };
  const w = tg();
  const start = w && w.initDataUnsafe && w.initDataUnsafe.start_param;
  if (start && /^[\w.-]{1,64}$/.test(start)) return { name: 'project', id: start };
  return { name: 'portfolio', id: null };
}

function navigate(hash) { location.hash = hash; }
function goBack() { history.back(); }

function renderNav(active) {
  clear(nav);
  const items = [['portfolio', '#/portfolio'], ['projects', '#/projects']];
  if (role === 'owner' || role === 'operator') items.push(['brief', '#/brief']); // як у шлюзі: brief лише owner і operator
  items.push(['chat', '#/chat']);
  items.forEach(([k, href]) => nav.appendChild(
    h('a', { href, 'aria-current': k === active ? 'page' : null }, icon(k, SIZE.nav), D.nav[k])));
}

let seq = 0;
async function show() {
  const route = parse();
  const def = ROUTES[route.name];
  if (def.needsId && !route.id) { navigate('#/portfolio'); return; }
  const mine = ++seq;
  renderNav(def.tab);
  const w = tg();
  if (w && w.BackButton) {
    w.BackButton.offClick(goBack);
    if (def.back) { w.BackButton.show(); w.BackButton.onClick(goBack); } else w.BackButton.hide();
  }
  clear(app);
  app.appendChild(stateBox(D.loading));
  try {
    const env = await getPage(def.page, route.id);
    if (mine !== seq) return;
    role = env.role || role;
    renderNav(def.tab);
    if (route.name === 'brief' && env.role === 'executor') throw new ApiError('denied', 'role');
    const nodes = def.render({ ...env, project_id: env.project_id || route.id }, { navigate, openProjects: false });
    clear(app);
    nodes.filter(Boolean).forEach((n) => app.appendChild(n));
    window.scrollTo(0, 0);
  } catch (e) {
    if (mine !== seq) return;
    clear(app);
    if (e instanceof ApiError && e.kind === 'nogateway') app.appendChild(stateBox(D.noGateway, D.noGatewayHint));
    else if (e instanceof ApiError && e.kind === 'bad' && (route.name === 'chat' || route.name === 'raci')) app.appendChild(stateBox(D.pending, D.pendingHint));
    else if (e instanceof ApiError && e.kind === 'denied') app.appendChild(stateBox(D.denied, e.detail === 'role' ? D.deniedRole : D.deniedAccess));
    else app.appendChild(stateBox(D.loadFail, null, show));
  }
}

initTheme();
const w = tg();
if (w) { try { w.ready(); w.expand(); } catch (e) { /* поза Telegram */ } }
window.addEventListener('hashchange', show);
show();
