# clone-intranet/ — Clone autenticado do intranet (Playwright)

Captura a casca visual (layout/CSS/JS/logos/menu) do `intranet.fiap.com.br` para dar credibilidade à demo.

## ⚠️ Salvaguardas de LGPD (obrigatórias)

- **Login interativo:** o Playwright abre um navegador real; **o Anthony loga manualmente** (Entra/MFA). Nada de credenciais no código.
- **`captura/` é gitignored** — a saída do clone (que pode conter PII de aluno) **NUNCA** entra no git.
- **`storageState.json` é gitignored** — contém os cookies de sessão do Anthony.
- Para a demo, usar só o **tema/casca**. Páginas com dados de aluno só se necessárias e **redatadas** antes de qualquer uso versionado.
- A demo final roda com **dados-semente nossos**, jamais com PII real.

Ver [`docs/DECISOES.md`](../docs/DECISOES.md) (D-003).

## Como usar

```bash
cd clone-intranet
npm install
npx playwright install chromium   # baixa o navegador (uma vez)

npm run login   # abre o navegador; VOCÊ loga (Entra/MFA); a sessão é salva em storageState.json
npm run crawl   # usa a sessão e salva a casca (HTML + CSS/JS/logos/fontes) em captura/
```

Parâmetros (variáveis de ambiente, opcionais):

| Var | Default | O quê |
|---|---|---|
| `INTRANET_URL` | `https://intranet.fiap.com.br` | URL base |
| `SEED_PATHS` | `/` | páginas de partida, separadas por vírgula |
| `MAX_PAGES` | `15` | teto de páginas (conservador p/ minimizar PII) |
| `MAX_DEPTH` | `1` | profundidade do crawl |

> `captura/` e `storageState.json` são **gitignored** — nunca entram no git.

