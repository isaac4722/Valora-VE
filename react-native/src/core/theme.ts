/**
 * ─── ValoraVE · Sistema de diseño «Ve» (puerto RN de theme.dart/ve_theme.dart) ───
 * Tokens EXACTOS del prototipo web de referencia: zinc neutro de precisión
 * estilo Linear/Vercel, tinta casi negra como primario (botón invertido
 * fg→bg), bordes 100 % y CERO sombras. El color de datos solo significa.
 *
 * Tipografía: 4 tamaños en TODO el árbol — 11 caption · 13.5 body ·
 * 17 title · 30 display (los pesos aportan la jerarquía, el tamaño no varía).
 */

export interface VeScheme {
  background: string;
  foreground: string;
  card: string;
  primary: string;
  primaryForeground: string;
  muted: string;
  mutedForeground: string;
  accent: string;
  destructive: string;
  border: string;
  lineStrong: string;
}

export const VE_LIGHT: VeScheme = {
  background: '#F7F9FC', // --bg
  foreground: '#111827', // --fg
  card: '#FFFFFF', // --surface
  primary: '#1F4E79', // azul-gris profundo
  primaryForeground: '#FFFFFF',
  muted: '#EEF2F7', // --subtle
  mutedForeground: '#5C6B80', // --muted
  accent: '#E3EAF3', // --hover
  destructive: '#B42318', // --neg
  border: '#D5DEE9', // --line
  lineStrong: '#B9C6D6', // --line-strong
};

export const VE_DARK: VeScheme = {
  background: '#0B0F17', // --bg
  foreground: '#E8EEF6', // --fg
  card: '#111827', // --surface
  primary: '#E8EEF6', // botón invertido fg→bg
  primaryForeground: '#0B0F17', // --bg
  muted: '#1B2534', // --subtle
  mutedForeground: '#94A3B8', // --muted
  accent: '#243246', // --hover
  destructive: '#F0705F', // --neg
  border: '#2A3850', // --line
  lineStrong: '#3B4A60', // --line-strong
};

/** Tintas semánticas de dinero y tasas (light/dark · prototipo). */
export interface VeInk {
  pos: string;
  neg: string;
  warn: string;
  manual: string;
  cop: string;
  brl: string;
  mxn: string;
  usdt: string;
}

export const VE_INK_LIGHT: VeInk = {
  pos: '#0E7A57',
  neg: '#B42318',
  warn: '#B45309',
  manual: '#5B4BC4',
  cop: '#5D6B13',
  brl: '#12873C',
  mxn: '#B03D90',
  usdt: '#17805F',
};

export const VE_INK_DARK: VeInk = {
  pos: '#3ECF9A',
  neg: '#F0705F',
  warn: '#F0A560',
  manual: '#9D90F2',
  cop: '#B5C65E',
  brl: '#5FCD84',
  mxn: '#E391CB',
  usdt: '#3FCB9C',
};

/** Familia tipográfica del sistema. */
export const VE_FONT = {
  sans: 'Inter',
  display: 'SpaceGrotesk',
  mono: 'JetBrainsMono',
} as const;

/** Escala única del sistema (v23.2: los tamaños NO varían por pantalla). */
export const VE_SIZE = {
  caption: 11,
  body: 13.5,
  title: 17,
  display: 30,
} as const;

/** Radios del sistema: tarjetas 16 · controles 12 · píldoras 999. */
export const VE_RADIUS = {
  card: 16,
  control: 12,
  pill: 999,
} as const;

/** Golpe mínimo del producto (44 — MVP-CRUD §9). */
export const VE_HIT = 44;

/** Tipos de texto ya resueltos (pesos de Inter). */
export function veText(color: string) {
  return {
    caption: (weight: '400' | '500' | '600' | '700' | '800' = '500') => ({
      fontFamily: VE_FONT.sans,
      fontSize: VE_SIZE.caption,
      fontWeight: weight,
      color,
    }),
    body: (weight: '400' | '500' | '600' | '700' | '800' = '400') => ({
      fontFamily: VE_FONT.sans,
      fontSize: VE_SIZE.body,
      fontWeight: weight,
      color,
    }),
    title: (weight: '600' | '700' | '800' = '700') => ({
      fontFamily: VE_FONT.sans,
      fontSize: VE_SIZE.title,
      fontWeight: weight,
      color,
    }),
    /** Cifras héroe: SpaceGrotesk con dígitos tabulares. */
    displayNum: (color2: string, weight: '600' | '700' = '700') => ({
      fontFamily: VE_FONT.display,
      fontSize: VE_SIZE.display,
      fontWeight: weight,
      color: color2,
      fontVariant: ['tabular-nums'] as const,
    }),
  };
}
