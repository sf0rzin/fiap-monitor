# clone-intranet/ — Clone autenticado do intranet (Playwright)

Captura a casca visual (layout/CSS/JS/logos/menu) do `intranet.fiap.com.br` para dar credibilidade à demo.

## ⚠️ Salvaguardas de LGPD (obrigatórias)

- **Login interativo:** o Playwright abre um navegador real; **o Anthony loga manualmente** (Entra/MFA). Nada de credenciais no código.
- **`captura/` é gitignored** — a saída do clone (que pode conter PII de aluno) **NUNCA** entra no git.
- **`storageState.json` é gitignored** — contém os cookies de sessão do Anthony.
- Para a demo, usar só o **tema/casca**. Páginas com dados de aluno só se necessárias e **redatadas** antes de qualquer uso versionado.
- A demo final roda com **dados-semente nossos**, jamais com PII real.

Ver [`docs/DECISOES.md`](../docs/DECISOES.md) (D-003). A ferramenta em si é construída no D1.
