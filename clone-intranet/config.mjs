// Configuração do clone. Tudo pode ser sobrescrito por variável de ambiente.
export const BASE_URL = process.env.INTRANET_URL || 'https://intranet.fiap.com.br';
export const OUT_DIR = process.env.OUT_DIR || 'captura';        // gitignored — NUNCA commitar
export const STATE_FILE = process.env.STATE_FILE || 'storageState.json'; // gitignored — cookies de sessão

// Pontos de partida do crawler (relativos ao BASE_URL).
export const SEED_PATHS = (process.env.SEED_PATHS || '/').split(',').map(s => s.trim()).filter(Boolean);

// Limites conservadores por padrão (minimiza captura de páginas com PII). Suba via env se precisar.
export const MAX_PAGES = Number(process.env.MAX_PAGES || 15);
export const MAX_DEPTH = Number(process.env.MAX_DEPTH || 1);

// Nunca seguir estes links (evita logout e áreas sensíveis óbvias).
export const DENY = [/log\s*out/i, /sign\s*-?\s*out/i, /\bsair\b/i, /logoff/i];
