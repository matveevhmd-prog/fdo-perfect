// Приймання W6.2 крок 4: Playwright 390 px, п'ять сторінок × світла/темна × owner/executor.
// Шлюз підміняється фікстурами з tests/fixtures (у продукті даних немає, п. 57). Запуск: node miniapp/tests/e2e.cjs [out_dir]
const http = require('http');
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const ROOT = path.resolve(__dirname, '..');
const FIX = path.join(__dirname, 'fixtures');
const OUT = process.argv[2] || path.join(__dirname, 'screens');
fs.mkdirSync(OUT, { recursive: true });

const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json' };
const server = http.createServer((req, res) => {
  const p = path.join(ROOT, decodeURIComponent(req.url.split('?')[0]).replace(/^\/$/, '/index.html'));
  if (!p.startsWith(ROOT) || !fs.existsSync(p) || fs.statSync(p).isDirectory()) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { 'Content-Type': MIME[path.extname(p)] || 'application/octet-stream' });
  fs.createReadStream(p).pipe(res);
});

const GW = 'https://gw.test/api';
const EMOJI = /[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B50}\u{2B55}\u{FE0F}]/u;
const MONEY_WORDS = /грн|тис\.|млн|Прибуток|Собівартість|Контракт|Рентабельність від собівартості/;

// [hash, fixtureKey, файл]
const PAGES = [
  ['#/portfolio', 'portfolio', 'portfolio'],
  ['#/projects', 'portfolio', 'projects'],
  ['#/project/DEMO-07', 'project', 'project'],
  ['#/project/DEMO-WIDE', 'project', 'project-wide', ['owner']], // смуга плану на всю ширину
  ['#/project/DEMO-EMPTY', 'project', 'project-docs-empty', ['owner']], // «Договір» і «Додаткові угоди»: порожній стан
  ['#/koshtorys/DEMO-06', 'koshtorys', 'koshtorys'],
  ['#/brief', 'brief', 'brief'],
  ['#/chat', 'chat', 'chat'],
  ['#/raci/DEMO-07', 'raci', 'raci'],
  ['#/evm', 'evm_portfolio', 'evm_portfolio'],
];

(async () => {
  await new Promise((r) => server.listen(0, r));
  const base = `http://127.0.0.1:${server.address().port}/`;
  const browser = await chromium.launch();
  const failures = [];
  const check = (cond, msg) => { if (!cond) failures.push(msg); };

  for (const W of [360, 390, 430]) {
  for (const role of ['owner', 'executor']) {
    for (const scheme of ['light', 'dark']) {
      const ctx = await browser.newContext({ viewport: { width: W, height: 844 }, deviceScaleFactor: 2, colorScheme: scheme, locale: 'uk-UA' });
      await ctx.route('**/*', (route) => {
        const u = route.request().url();
        if (u.startsWith(base)) {
          if (u.endsWith('/config.json')) return route.fulfill({ contentType: 'application/json', body: JSON.stringify({ gateway_url: GW, bot_username: '' }) });
          return route.continue();
        }
        if (u === GW) {
          const body = JSON.parse(route.request().postData() || '{}');
          const f0 = path.join(FIX, `${body.page}.${role}.${body.project_id}.json`);
          const f = fs.existsSync(f0) ? f0 : path.join(FIX, `${body.page}.${role}.json`);
          if (!fs.existsSync(f)) return route.fulfill({ status: 404, body: '{}' });
          return route.fulfill({ contentType: 'application/json', headers: { 'access-control-allow-origin': '*' }, body: fs.readFileSync(f) });
        }
        return route.abort(); // шрифти й telegram-web-app.js поза пісочницею
      });
      const page = await ctx.newPage();
      const errors = [];
      page.on('pageerror', (e) => errors.push(String(e)));
      for (const [hash, key, name, onlyRoles] of PAGES) {
        if (onlyRoles && !onlyRoles.includes(role)) continue;
        await page.goto(base + hash);
        await page.waitForSelector('#app .head, #app .state', { timeout: 5000 });
        await page.waitForTimeout(150);
        const tag = `${name}.${role}.${scheme}.${W}`;
        const text = await page.evaluate(() => document.body.innerText);
        const sw = await page.evaluate(() => document.documentElement.scrollWidth);
        check(sw <= W, `${tag}: горизонтальний скрол (${sw})`);
        check(!EMOJI.test(text), `${tag}: емодзі на екрані`);
        check(!/жовт|yellow/i.test(await page.content()), `${tag}: yellow у розмітці`);
        if (role === 'executor' && key !== 'brief') check(!MONEY_WORDS.test(text.replace(/Рентабельність від контракту|Рентабельність від собівартості|Рентабельність/g, '')), `${tag}: гроші на екрані виконавця: ${(text.match(MONEY_WORDS) || [])[0]}`);
        if (role === 'executor' && key === 'brief') check(/Доступ не надано/.test(text), `${tag}: немає «Доступ не надано»`);
        if (role === 'executor') {
          const navN = await page.locator('#nav a').count();
          check(navN === 3, `${tag}: панель виконавця має ${navN} пунктів`);
        } else {
          const navN = await page.locator('#nav a').count();
          check(navN === 4, `${tag}: панель власника має ${navN} пунктів`);
        }
        if (key === 'chat' && role === 'executor') check(!/грошей на ЗП|касового розриву|річний план по прибутку/.test(text), `${tag}: питання про гроші`);
        if (name === 'project' && role === 'owner') {
          check((await page.locator('#app svg[role="img"][aria-label^="Тижневий графік"]').count()) === 1, `${tag}: немає тижневого графіка`);
          check((await page.locator('#app svg polyline').count()) === 2, `${tag}: графік без двох ліній`);
        }
        if (key === 'project' && role === 'owner') {
          const rows = await page.locator('#app .card-row .link').allInnerTexts();
          const flat = rows.map((x) => x.replace(/\s+/g, ' '));
          check(flat.some((x) => x.startsWith('Договір')), `${tag}: немає рядка «Договір»`);
          check(flat.some((x) => /^Додаткові угоди/.test(x)), `${tag}: немає рядка «Додаткові угоди»`);
          check(!flat.some((x) => /^(Контракт|ДУ)\b/.test(x)), `${tag}: лишився рядок «Контракт» або «ДУ»`);
          if (name === 'project-docs-empty') check(flat.filter((x) => /не додано/.test(x)).length === 2, `${tag}: порожній стан без двох «не додано»`);
          else if (name === 'project') {
            check(flat.some((x) => /^Додаткові угоди, 2$/.test(x)), `${tag}: немає «Додаткові угоди, 2»`);
            check((await page.locator('#app .card-row a.link').count()) === 2, `${tag}: очікувалось 2 посилання (договір і ДУ-1)`);
            check(flat.filter((x) => /не додано/.test(x)).length === 1, `${tag}: ДУ-2 без файлу має показати «не додано»`);
          }
        }
        if (name === 'raci' && role === 'owner') check((await page.locator('#app .raci-row').count()) === 7, `${tag}: RACI без 7 рядків`);
        if (name === 'projects') check((await page.locator('#app button.kv').count()) > 0, `${tag}: порожній список проєктів`);
        // тон: план зелений, мінус червоний
        if (key === 'portfolio' && role === 'owner') {
          const planGreen = await page.$$eval('.g5.row > span:nth-child(2)', (els) => els.every((e) => e.classList.contains('t-green')));
          const minusRed = await page.$$eval('.g5.row > span:nth-child(5)', (els) => els.filter((e) => e.textContent.startsWith('\u2212')).every((e) => e.classList.contains('t-red')));
          check(planGreen, `${tag}: плановий показник не зелений`);
          check(minusRed, `${tag}: мінус не червоний`);
        }
        if (name === 'project' || name === 'evm_portfolio') {
          await page.waitForTimeout(150);
          const body = await page.evaluate(() => document.body.innerText);
          check(/EVM \(класичний\)/.test(body), `${tag}: немає розділу «EVM (класичний)»`);
          check(/CPI/.test(body) && /SPI/.test(body) && /TCPI/.test(body), `${tag}: немає CPI/SPI/TCPI`);
          check(!/Готовність ПМа|Ефективність|Зроблено ÷/.test(body.split('EVM (класичний)').slice(1).join('')), `${tag}: назви Archi в розділі EVM`);
          check(/Станом на \d{2}\.\d{2}\.\d{4}/.test(body), `${tag}: немає «Станом на»`);
          const evmText = body.split('EVM (класичний)').slice(1).join('');
          if (role === 'executor') check(!/BAC|PV\b|\bEV\b|\bAC\b|CV|SV|EAC|ETC|VAC|грн/.test(evmText), `${tag}: грошові показники EVM у виконавця`);
          else check(/BAC/.test(evmText) && /VAC/.test(evmText), `${tag}: немає сум EVM у власника`);
          check((await page.locator('.evm-idx .v').first().textContent()).replace(/\s/g, '') .includes(','), `${tag}: індекс без десяткової частини`);
          const evmBlock = await page.evaluate(() => (document.querySelector('.evm-idx') ? document.querySelector('.evm-idx').closest('section').innerHTML : ''));
          check(!/t-red|t-green/.test(evmBlock), `${tag}: колір за порогами в розділі EVM`);
          const order = await page.evaluate(() => Array.from(document.querySelectorAll('section.sec h2')).map((e) => e.textContent));
          if (name === 'project') check(order.indexOf('EVM (класичний)') > order.indexOf('Акти й оплати'), `${tag}: EVM не після «Акти й оплати»`);
        }
        // верстка: слова не рвуться посеред слова; підписи смуг ETC не обрізані; контент не під нижньою панеллю
        const broken = await page.evaluate(() => {
          const bad = [];
          const walker = document.createTreeWalker(document.getElementById('app'), NodeFilter.SHOW_TEXT);
          for (let n = walker.nextNode(); n; n = walker.nextNode()) {
            const re = /[^\s]+/g; let m;
            while ((m = re.exec(n.data))) {
              if (m[0].length < 4) continue;
              const r = document.createRange(); r.setStart(n, m.index); r.setEnd(n, m.index + m[0].length);
              const rects = Array.from(r.getClientRects()).filter((x) => x.width > 0);
              if (rects.length > 1 && new Set(rects.map((x) => Math.round(x.top))).size > 1) bad.push(m[0]);
            }
          }
          return bad;
        });
        check(broken.length === 0, `${tag}: слово розірване посеред слова: ${broken.slice(0, 3).join(', ')}`);
        const clipped = await page.$$eval('.seg-cap, .seg, .bar-end span', (els) => els.filter((e) => getComputedStyle(e).textOverflow === 'ellipsis' || e.scrollWidth > e.clientWidth + 1).map((e) => e.textContent));
        check(clipped.length === 0, `${tag}: обрізаний підпис у смугах ETC: ${clipped.join(', ')}`);
        const barsOk = await page.$$eval('.bar-block', (bs) => bs.every((b) => b.getBoundingClientRect().right <= document.documentElement.clientWidth));
        check(barsOk, `${tag}: смуга ETC виходить за екран`);
        const endLbl = await page.$$eval('.bar-end span', (els) => els.every((e) => { const r = e.getBoundingClientRect(); return r.left >= 0 && r.right <= document.documentElement.clientWidth; }));
        check(endLbl, `${tag}: підпис над кінцем плану зрізаний`);
        // сусідні клітинки таблиць не злипаються (мін. зазор 6 px)
        const tight = await page.$$eval('.grid.row, .grid.hd', (rows) => rows.flatMap((r) => {
          const cells = Array.from(r.children).filter((c) => c.textContent.trim());
          const bad = [];
          for (let i = 1; i < cells.length; i++) {
            const a = cells[i - 1], b = cells[i];
            const ra = a.classList.contains('lbl') ? null : a.getBoundingClientRect();
            if (!ra) continue;
            const ta = document.createRange(); ta.selectNodeContents(a);
            const tb = document.createRange(); tb.selectNodeContents(b);
            const ea = ta.getBoundingClientRect(), eb = tb.getBoundingClientRect();
            if (eb.left - ea.right < 6 && eb.left >= ea.left) bad.push(`${a.textContent}|${b.textContent}`);
          }
          return bad;
        }));
        check(tight.length === 0, `${tag}: клітинки таблиці злипаються: ${tight.slice(0, 3).join(', ')}`);
        await page.evaluate(() => window.scrollTo(0, document.body.scrollHeight));
        const gap = await page.evaluate(() => { const nav = document.getElementById('nav'); const app = document.getElementById('app'); const last = app.lastElementChild; return nav.getBoundingClientRect().top - last.getBoundingClientRect().bottom; });
        check(gap >= 0, `${tag}: останній елемент під нижньою панеллю (${gap})`);
        await page.screenshot({ path: path.join(OUT, `${tag}.png`), fullPage: true });
      }
      check(errors.length === 0, `${role}/${scheme}/${W}: помилки JS: ${errors.join('; ')}`);
      await ctx.close();
    }
  }
  }
  {
    const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, locale: 'uk-UA' });
    await ctx.route('**/*', (route) => {
      const u = route.request().url();
      if (u.startsWith(base)) {
        if (u.endsWith('/config.json')) return route.fulfill({ contentType: 'application/json', body: JSON.stringify({ gateway_url: GW, bot_username: '' }) });
        return route.continue();
      }
      if (u === GW) {
        const body = JSON.parse(route.request().postData() || '{}');
        const f = path.join(FIX, body.page === 'evm' ? 'evm.owner.DEMO-10.json' : `${body.page}.owner.json`);
        return route.fulfill({ contentType: 'application/json', headers: { 'access-control-allow-origin': '*' }, body: fs.readFileSync(f) });
      }
      return route.abort();
    });
    const page = await ctx.newPage();
    await page.goto(base + '#/project/DEMO-10');
    await page.waitForSelector('.evm-empty', { timeout: 5000 });
    const t = await page.evaluate(() => document.body.innerText);
    check(/Базовий план не заданий/.test(t), 'noplan: немає «Базовий план не заданий»');
    check(!/CPI/.test(t), 'noplan: показані індекси без плану');
    await page.screenshot({ path: path.join(OUT, 'project.noplan.owner.light.png'), fullPage: true });
    await ctx.close();
  }
  await browser.close();
  server.close();
  if (failures.length) { console.error('ПРОВАЛИ:\n' + failures.join('\n')); process.exit(1); }
  console.log('e2e: усі перевірки пройдено; скріни в ' + OUT);
})();
