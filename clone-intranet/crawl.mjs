// crawl.mjs — usa a sessão salva (storageState.json) para capturar a casca do intranet:
// salva o HTML renderizado das páginas + todos os assets (CSS/JS/imagens/fontes) que o
// navegador carregar, espelhando a estrutura de URLs. Estilo HTTrack, mas autenticado.
//
// ⚠️ LGPD: a saída fica em captura/ (gitignored). Revise antes de qualquer uso versionado.
import { chromium } from 'playwright';
import { promises as fs } from 'fs';
import path from 'path';
import { BASE_URL, OUT_DIR, STATE_FILE, SEED_PATHS, MAX_PAGES, MAX_DEPTH, DENY } from './config.mjs';

const origin = new URL(BASE_URL).origin;
const INTRANET_HOST = new URL(BASE_URL).host;

try {
  await fs.access(STATE_FILE);
} catch {
  console.error(`[clone] ${STATE_FILE} não existe. Rode primeiro:  npm run login`);
  process.exit(1);
}

const browser = await chromium.launch({ headless: true });
const context = await browser.newContext({ storageState: STATE_FILE });
const page = await context.newPage();

// Captura todo asset do intranet que a página carregar.
const savedAssets = new Set();
page.on('response', async (resp) => {
  try {
    const url = new URL(resp.url());
    if (url.host !== INTRANET_HOST) return; // só assets do próprio intranet
    const ct = resp.headers()['content-type'] || '';
    if (!/css|javascript|image|font|woff|ttf|svg|json|html/i.test(ct)) return;
    let p = decodeURIComponent(url.pathname);
    if (p === '' || p.endsWith('/')) p += 'index.html';
    const dest = path.join(OUT_DIR, 'assets', url.host, p);
    if (savedAssets.has(dest)) return;
    savedAssets.add(dest);
    const body = await resp.body().catch(() => null);
    if (!body) return;
    await fs.mkdir(path.dirname(dest), { recursive: true });
    await fs.writeFile(dest, body);
  } catch { /* ignora assets problemáticos */ }
});

const visited = new Set();
const denied = (u) => DENY.some((rx) => rx.test(u));
const queue = SEED_PATHS.map((p) => ({ url: new URL(p, BASE_URL).href, depth: 0 }));

let count = 0;
while (queue.length && count < MAX_PAGES) {
  const { url, depth } = queue.shift();
  if (visited.has(url) || denied(url)) continue;
  visited.add(url);
  count++;
  console.log(`[clone] (${count}/${MAX_PAGES}) d${depth}  ${url}`);

  try {
    await page.goto(url, { waitUntil: 'networkidle', timeout: 45000 });
  } catch (e) {
    console.log(`   ! falhou: ${String(e.message).split('\n')[0]}`);
    continue;
  }

  // Salva o HTML renderizado da página.
  const html = await page.content();
  const slug = (new URL(url).pathname.replace(/[^a-z0-9]+/gi, '_').replace(/^_|_$/g, '')) || 'index';
  await fs.mkdir(path.join(OUT_DIR, 'pages'), { recursive: true });
  await fs.writeFile(path.join(OUT_DIR, 'pages', `${slug}.html`), html, 'utf8');

  // Enfileira links do mesmo domínio (respeitando profundidade e deny-list).
  if (depth < MAX_DEPTH) {
    const links = await page.$$eval('a[href]', (as) => as.map((a) => a.href));
    for (const l of links) {
      try {
        const lu = new URL(l);
        if (lu.origin === origin && !visited.has(lu.href) && !denied(lu.href)) {
          queue.push({ url: lu.href, depth: depth + 1 });
        }
      } catch { /* href inválido */ }
    }
  }
}

await browser.close();
console.log(`\n[clone] ✅ Pronto. ${count} páginas e ${savedAssets.size} assets salvos em ${OUT_DIR}/`);
console.log('[clone] ⚠️  LGPD: revise o conteúdo capturado; nada de captura/ vai pro git.');
