/** The app's themes, from the JSON files it ships with. */
export interface Palette {
  name: string;
  isDark: boolean;
  surface: string;
  background: string;
  raised: string;
  text: string;
  secondaryText: string;
  pen: string;
  onPen: string;
  added: string;
  removed: string;
  syntax: Record<string, string>;
}

const all = Object.values(
  import.meta.glob<Palette>('../../../Core/Sources/Appearance/Resources/Palettes/*.json', { eager: true, import: 'default' }),
).sort((one, other) => one.name.localeCompare(other.name));

/** The two the app starts with. The page follows the system between them until someone picks a theme. */
const defaults = ['GitHub Light', 'Graphite'];

export const palettes = [
  ...defaults.map((name) => all.find((palette) => palette.name === name)!),
  ...all.filter((palette) => !defaults.includes(palette.name)),
];

export const paletteId = (palette: Palette) => palette.name.toLowerCase().replaceAll(' ', '-');

/** Its colours as custom properties, named by their job like in the app. */
function declarations(palette: Palette): string {
  const { surface, background, raised, text, secondaryText, pen, onPen, added, removed, syntax } = palette;
  const colors = {
    surface, background, raised, text, 'secondary-text': secondaryText, pen, 'on-pen': onPen, added, removed,
    ...Object.fromEntries(Object.entries(syntax).map(([role, color]) => [`syntax-${role}`, color])),
  };
  return `color-scheme:${palette.isDark ? 'dark' : 'light'};${Object.entries(colors).map(([name, color]) => `--${name}:${color}`).join(';')}`;
}

const [light, dark] = palettes;

export const paletteCss = [
  `:root{${declarations(light)}}`,
  `@media (prefers-color-scheme:dark){:root{${declarations(dark)}}}`,
  ...palettes.map((palette) => `:root[data-palette="${paletteId(palette)}"],[data-swatch="${paletteId(palette)}"]{${declarations(palette)}}`),
].join('\n');
