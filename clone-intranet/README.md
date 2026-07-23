# `clone-intranet/` — Authenticated intranet capture

This Playwright utility captures the intranet's visual shell—layout, CSS, JavaScript, logos, and navigation—to make the prototype visually credible.

## Privacy safeguards

- Authentication is interactive. The operator completes Entra ID and MFA in a real browser; credentials are never stored in code.
- `capture/` is ignored by Git because its output may contain personal data.
- `storageState.json` is ignored by Git because it contains authenticated session cookies.
- Only the visual shell should be used in the demo. Any captured student information must be removed before versioning.
- The application runs with deterministic seed data, never real student data.

## Usage

```bash
cd clone-intranet
npm install
npx playwright install chromium

npm run login
SEED_PATHS=https://intranet.fiap.com.br/home MAX_PAGES=25 npm run crawl
```

During login, create `done.txt` on the desktop after the authenticated intranet page is visible. The script then stores the session in `storageState.json`.

| Variable | Default | Purpose |
|---|---|---|
| `INTRANET_URL` | `https://intranet.fiap.com.br` | Base URL |
| `SEED_PATHS` | `/` | Comma-separated starting pages |
| `MAX_PAGES` | `15` | Conservative page limit |
| `MAX_DEPTH` | `1` | Crawl depth |

When using Git Bash, pass complete URLs in `SEED_PATHS`; a value beginning with `/` may be converted into a Windows path by MSYS.
