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
  ['#/koshtorys/DEMO-06', 'koshtorys', 'koshtorys'],
  ['#/brief', 'brief', 'brief'],
  ['#/chat', 'chat', 'chat'],
  ['#/raci/DEMO-07', 'raci', 'raci'],
];

(async () => {
  await new Promise((r) => server.listen(0, r));
  const base = `http://127.0.0.1:${server.address().port}/`;
  const browser = await chromium.launch();
  const failures = [];
  const check = (cond, msg) => { if (!cond) failures.push(msg); };

  for (const role of ['owner', 'executor']) {
    for (const scheme of ['light', 'dark']) {
      const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, colorScheme: scheme, locale: 'uk-UA' });
      await ctx.route('**/*', (route) => {
        const u = route.request().url();
        if (u.startsWith(base)) {
          if (u.endsWith('/config.json')) return route.fulfill({ contentType: 'application/json', body: JSON.stringify({ gateway_url: GW, bot_username: '' }) });
          return route.continue();
        }
        if (u === GW) {
          const body = JSON.parse(route.request().postData() || '{}');
          const f = path.join(FIX, `${body.page}.${role}.json`);
          if (!fs.existsSync(f)) return route.fulfill({ status: 404, body: '{}' });
          return route.fulfill({ contentType: 'application/json', headers: { 'access-control-allow-origin': '*' }, body: fs.readFileSync(f) });
        }
        return route.abort(); // шрифти й telegram-web-app.js поза пісочницею
      });
      const page = await ctx.newPage();
      const errors = [];
      page.on('pageerror', (e) => errors.push(String(e)));
      for (const [hash, key, name] of PAGES) {
        await page.goto(base + hash);
        await page.waitForSelector('#app .head, #app .state', { timeout: 5000 });
        await page.waitForTimeout(150);
        const tag = `${name}.${role}.${scheme}`;
        const text = await page.evaluate(() => document.body.innerText);
        const sw = await page.evaluate(() => document.documentElement.scrollWidth);
        check(sw <= 390, `${tag}: горизонтальний скрол (${sw})`);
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
        if (name === 'projects') check((await page.locator('#app button.kv').count()) > 0, `${tag}: порожній список проєктів`);
        // тон: план зелений, мінус червоний
        if (key === 'portfolio' && role === 'owner') {
          const planGreen = await page.$$eval('.g5.row > span:nth-child(2)', (els) => els.every((e) => e.classList.contains('t-green')));
          const minusRed = await page.$$eval('.g5.row > span:nth-child(5)', (els) => els.filter((e) => e.textContent.startsWith('\u2212')).every((e) => e.classList.contains('t-red')));
          check(planGreen, `${tag}: плановий показник не зелений`);
          check(minusRed, `${tag}: мінус не червоний`);
        }
        await page.screenshot({ path: path.join(OUT, `${tag}.png`), fullPage: true });
      }
      check(errors.length === 0, `${role}/${scheme}: помилки JS: ${errors.join('; ')}`);
      await ctx.close();
    }
  }
  await browser.close();
  server.close();
  if (failures.length) { console.error('ПРОВАЛИ:\n' + failures.join('\n')); process.exit(1); }
  console.log('e2e: усі перевірки пройдено; скріни в ' + OUT);
})();
