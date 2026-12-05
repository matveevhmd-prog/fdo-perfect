// Тема за темою Telegram (світла/темна); поза Telegram — за системною.
export function tg() {
  return (window.Telegram && window.Telegram.WebApp) || null;
}

function apply(scheme) {
  document.documentElement.setAttribute('data-theme', scheme === 'dark' ? 'dark' : 'light');
  const w = tg();
  if (w && w.setHeaderColor) {
    try {
      const band = getComputedStyle(document.documentElement).getPropertyValue('--band').trim();
      w.setHeaderColor(band); w.setBackgroundColor(band);
    } catch (e) { /* старі клієнти без методів */ }
  }
}

export function initTheme() {
  const w = tg();
  const mq = window.matchMedia ? window.matchMedia('(prefers-color-scheme: dark)') : null;
  const pick = () => (w && w.colorScheme) ? w.colorScheme : (mq && mq.matches ? 'dark' : 'light');
  apply(pick());
  if (w && w.onEvent) w.onEvent('themeChanged', () => apply(pick()));
  else if (mq && mq.addEventListener) mq.addEventListener('change', () => apply(pick()));
}
