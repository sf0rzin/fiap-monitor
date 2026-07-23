// Uses the authenticated Playwright session to capture rendered pages and their
// CSS, JavaScript, image, and font assets while preserving URL structure.
// The output directory is ignored by Git and must be reviewed before any reuse.
import { chromium } from 'playwright';
import { promises as fs } from 'fs';
import path from 'path';
import { BASE_URL, OUT_DIR, STATE_FILE, SEED_PATHS, MAX_PAGES, MAX_DEPTH, DENY } from './config.mjs';

const origin = new URL(BASE_URL).origin;
const INTRANET_HOST = new URL(BASE_URL).host;

try {
  await fs.access(STATE_FILE);
} catch {
  console.error(`[capture] ${STATE_FILE} does not exist. Run npm run login first.`);
  process.exit(1);
}

const browser = await chromium.launch({ headless: true });
const context = await browser.newContext({ storageState: STATE_FILE });
const page = await context.newPage();

const savedAssets = new Set();
page.on('response', async (response) => {
  try {
    const url = new URL(response.url());
    if (url.host !== INTRANET_HOST) return;
    const contentType = response.headers()['content-type'] || '';
    if (!/css|javascript|image|font|woff|ttf|svg|json|html/i.test(contentType)) return;
    let pagePath = decodeURIComponent(url.pathname);
    if (pagePath === '' || pagePath.endsWith('/')) pagePath += 'index.html';
    const destination = path.join(OUT_DIR, 'assets', url.host, pagePath);
    if (savedAssets.has(destination)) return;
    savedAssets.add(destination);
    const body = await response.body().catch(() => null);
    if (!body) return;
    await fs.mkdir(path.dirname(destination), { recursive: true });
    await fs.writeFile(destination, body);
  } catch { /* Ignore malformed or unavailable assets. */ }
});

const visited = new Set();
const denied = (url) => DENY.some((pattern) => pattern.test(url));
const queue = SEED_PATHS.map((seedPath) => ({ url: new URL(seedPath, BASE_URL).href, depth: 0 }));

let count = 0;
while (queue.length && count < MAX_PAGES) {
  const { url, depth } = queue.shift();
  if (visited.has(url) || denied(url)) continue;
  visited.add(url);
  count++;
  console.log(`[capture] (${count}/${MAX_PAGES}) depth=${depth} ${url}`);

  try {
    await page.goto(url, { waitUntil: 'networkidle', timeout: 45000 });
  } catch (error) {
    console.log(`   Failed: ${String(error.message).split('\n')[0]}`);
    continue;
  }

  const html = await page.content();
  const slug = (new URL(url).pathname.replace(/[^a-z0-9]+/gi, '_').replace(/^_|_$/g, '')) || 'index';
  await fs.mkdir(path.join(OUT_DIR, 'pages'), { recursive: true });
  await fs.writeFile(path.join(OUT_DIR, 'pages', `${slug}.html`), html, 'utf8');

  if (depth < MAX_DEPTH) {
    const links = await page.$$eval('a[href]', (anchors) => anchors.map((anchor) => anchor.href));
    for (const link of links) {
      try {
        const linkedUrl = new URL(link);
        if (linkedUrl.origin === origin && !visited.has(linkedUrl.href) && !denied(linkedUrl.href)) {
          queue.push({ url: linkedUrl.href, depth: depth + 1 });
        }
      } catch { /* Ignore invalid href values. */ }
    }
  }
}

await browser.close();
console.log(`\n[capture] Done. Saved ${count} pages and ${savedAssets.size} assets under ${OUT_DIR}/.`);
console.log('[capture] Review captured content for personal data. The capture directory is never committed.');
