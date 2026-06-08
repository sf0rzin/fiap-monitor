// login.mjs — abre um navegador real para o Anthony logar manualmente (Entra/SSO).
// A sessão é salva quando ELE sinaliza criando um arquivo "feito.txt" na área de trabalho
// (à prova de bala: foge de detecção por HSTS/cookie/campo-de-senha — o humano confirma).
import { chromium } from 'playwright';
import fs from 'fs';
import path from 'path';
import { BASE_URL, STATE_FILE } from './config.mjs';

const home = process.env.USERPROFILE || process.env.HOME || '.';
const watch = [
  path.join(home, 'Desktop', 'feito.txt'),
  path.join(home, 'OneDrive', 'Desktop', 'feito.txt'),
  path.join(process.cwd(), 'feito.txt'),
];
try {
  for (const d of fs.readdirSync(home)) {
    if (/^OneDrive/i.test(d)) watch.push(path.join(home, d, 'Desktop', 'feito.txt'));
  }
} catch { /* ok */ }
const watchPaths = [...new Set(watch)];

console.log('\n[clone] Abrindo navegador. FAÇA O LOGIN normalmente (Entra/Microsoft).');
console.log('[clone] >>> Quando estiver REALMENTE vendo o intranet autenticado (o dashboard, em https),');
console.log('[clone] >>> crie um arquivo vazio chamado "feito.txt". Vou vigiar estes caminhos:');
watchPaths.forEach((p) => console.log('     - ' + p));
console.log('[clone] Dica: se o navegador travar num "http://intranet...", troque pra "https://" na barra e recarregue.');
console.log('[clone] Assim que o "feito.txt" aparecer, eu salvo a sessão e fecho.\n');

const browser = await chromium.launch({ headless: false });
const context = await browser.newContext({ viewport: { width: 1366, height: 850 } });
const page = await context.newPage();

let closed = false;
const mark = () => { closed = true; };
page.on('close', mark);
context.on('close', mark);
browser.on('disconnected', mark);

await page.goto(BASE_URL, { waitUntil: 'domcontentloaded' }).catch(() => {});

const signal = () => watchPaths.find((p) => { try { return fs.existsSync(p); } catch { return false; } });

const DEADLINE = Date.now() + 20 * 60 * 1000; // 20 minutos
let saved = false;

while (Date.now() < DEADLINE && !saved && !closed) {
  await new Promise((r) => setTimeout(r, 1500));
  if (closed) break;

  const hit = signal();
  if (!hit) continue;

  let url = '';
  try { url = page.url(); } catch { /* página em transição */ }
  try {
    await context.storageState({ path: STATE_FILE });
    const cookies = await context.cookies(BASE_URL).catch(() => []);
    saved = true;
    console.log(`\n[clone] ✅ SESSÃO SALVA (sinal em: ${hit}).`);
    console.log(`[clone] 📊 Cookies do intranet capturados: ${cookies.length}  |  nomes: [${cookies.map((c) => c.name).join(', ')}]`);
    console.log(`[clone] 📍 URL atual no navegador: ${url}`);
  } catch (e) {
    console.log('[clone] ⚠️ erro ao salvar: ' + String(e && e.message));
  }
  for (const p of watchPaths) { try { fs.unlinkSync(p); } catch { /* ok */ } } // limpa o sinal
}

if (!saved) {
  console.log(closed ? '\n[clone] Janela fechada antes do sinal "feito.txt".' : '\n[clone] Tempo esgotado sem "feito.txt".');
}
try { await browser.close(); } catch { /* já fechado */ }
process.exit(saved ? 0 : 1);
