// login.mjs — abre um navegador real para o Anthony logar manualmente (Entra/MFA)
// e salva a sessão autenticada em storageState.json (gitignored).
import { chromium } from 'playwright';
import { BASE_URL, STATE_FILE } from './config.mjs';

const INTRANET_HOST = new URL(BASE_URL).host;

console.log(`\n[clone] Abrindo navegador em ${BASE_URL}`);
console.log('[clone] >>> FAÇA O LOGIN (Entra/MFA) na janela que abriu.');
console.log('[clone] Assim que você estiver autenticado e de volta no intranet, eu salvo a sessão automaticamente.');
console.log('[clone] NÃO feche a janela até aparecer "SESSÃO SALVA".\n');

const browser = await chromium.launch({ headless: false });
const context = await browser.newContext({ viewport: { width: 1366, height: 850 } });
const page = await context.newPage();
await page.goto(BASE_URL, { waitUntil: 'domcontentloaded' }).catch(() => {});

const DEADLINE = Date.now() + 10 * 60 * 1000; // 10 minutos para logar
let saved = false;

while (Date.now() < DEADLINE && !saved) {
  await page.waitForTimeout(3000);
  let host = '';
  try { host = new URL(page.url()).host; } catch { /* página em transição */ }
  if (host !== INTRANET_HOST) continue; // ainda no Microsoft/Entra

  const cookies = await context.cookies(BASE_URL);
  const authish = cookies.length > 0 &&
    cookies.some(c => c.httpOnly || /auth|sess|aspnet|idsrv|estsauth|fedauth|fiap/i.test(c.name));

  if (authish) {
    await page.waitForTimeout(2000); // deixa os cookies assentarem
    await context.storageState({ path: STATE_FILE });
    saved = true;
    console.log(`\n[clone] ✅ SESSÃO SALVA em ${STATE_FILE} (${cookies.length} cookies do intranet).`);
    console.log('[clone] Agora rode:  npm run crawl\n');
  } else {
    console.log('[clone] ...aguardando login (ainda não parece autenticado no intranet).');
  }
}

if (!saved) {
  console.log('\n[clone] ⏱️  Tempo esgotado sem detectar login. Rode de novo:  npm run login');
}
await browser.close();
process.exit(saved ? 0 : 1);
