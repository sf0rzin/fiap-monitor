// Opens a real browser for interactive Entra ID and MFA authentication.
// The operator confirms success by creating done.txt on the desktop. This avoids
// unreliable detection based on cookies, password fields, or redirects.
import { chromium } from 'playwright';
import fs from 'fs';
import path from 'path';
import { BASE_URL, STATE_FILE } from './config.mjs';

const home = process.env.USERPROFILE || process.env.HOME || '.';
const watch = [
  path.join(home, 'Desktop', 'done.txt'),
  path.join(home, 'OneDrive', 'Desktop', 'done.txt'),
  path.join(process.cwd(), 'done.txt'),
];
try {
  for (const directory of fs.readdirSync(home)) {
    if (/^OneDrive/i.test(directory)) watch.push(path.join(home, directory, 'Desktop', 'done.txt'));
  }
} catch { /* Optional OneDrive discovery. */ }
const watchPaths = [...new Set(watch)];

console.log('\n[capture] Opening the browser. Sign in normally through Entra ID and Microsoft.');
console.log('[capture] When the authenticated intranet dashboard is visible over HTTPS,');
console.log('[capture] create an empty file named done.txt. Watching:');
watchPaths.forEach((filePath) => console.log('     - ' + filePath));
console.log('[capture] If the browser stops at an http:// intranet URL, switch it to https:// and reload.');
console.log('[capture] The session will be saved and the browser closed after done.txt appears.\n');

const browser = await chromium.launch({ headless: false });
const context = await browser.newContext({ viewport: { width: 1366, height: 850 } });
const page = await context.newPage();

let closed = false;
const markClosed = () => { closed = true; };
page.on('close', markClosed);
context.on('close', markClosed);
browser.on('disconnected', markClosed);

await page.goto(BASE_URL, { waitUntil: 'domcontentloaded' }).catch(() => {});

const signal = () => watchPaths.find((filePath) => {
  try { return fs.existsSync(filePath); } catch { return false; }
});

const DEADLINE = Date.now() + 20 * 60 * 1000;
let saved = false;

while (Date.now() < DEADLINE && !saved && !closed) {
  await new Promise((resolve) => setTimeout(resolve, 1500));
  if (closed) break;

  const hit = signal();
  if (!hit) continue;

  let url = '';
  try { url = page.url(); } catch { /* The page may be navigating. */ }
  try {
    await context.storageState({ path: STATE_FILE });
    const cookies = await context.cookies(BASE_URL).catch(() => []);
    saved = true;
    console.log(`\n[capture] Session saved after signal: ${hit}`);
    console.log(`[capture] Captured intranet cookies: ${cookies.length}; names: [${cookies.map((cookie) => cookie.name).join(', ')}]`);
    console.log(`[capture] Current browser URL: ${url}`);
  } catch (error) {
    console.log('[capture] Could not save the session: ' + String(error && error.message));
  }
  for (const filePath of watchPaths) {
    try { fs.unlinkSync(filePath); } catch { /* The signal is optional in each path. */ }
  }
}

if (!saved) {
  console.log(closed
    ? '\n[capture] The browser closed before done.txt appeared.'
    : '\n[capture] Timed out before done.txt appeared.');
}
try { await browser.close(); } catch { /* Already closed. */ }
process.exit(saved ? 0 : 1);
