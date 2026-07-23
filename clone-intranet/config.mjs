// Capture configuration. Every value can be overridden through the environment.
export const BASE_URL = process.env.INTRANET_URL || 'https://intranet.fiap.com.br';
export const OUT_DIR = process.env.OUT_DIR || 'capture';
export const STATE_FILE = process.env.STATE_FILE || 'storageState.json';

// Crawler entry points relative to BASE_URL.
export const SEED_PATHS = (process.env.SEED_PATHS || '/').split(',').map(s => s.trim()).filter(Boolean);

// Conservative defaults minimize the capture of pages that may contain personal data.
export const MAX_PAGES = Number(process.env.MAX_PAGES || 15);
export const MAX_DEPTH = Number(process.env.MAX_DEPTH || 1);

// Never follow logout links or obviously sensitive areas.
export const DENY = [/log\s*out/i, /sign\s*-?\s*out/i, /\bsair\b/i, /logoff/i];
