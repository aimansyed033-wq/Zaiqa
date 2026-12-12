// Zaiqa design tokens — taken from the reference UI (soft pastel cards, black pill nav).
// Light and dark colours. Screens read `colors.x` while drawing, so switching the look
// (Profile → Appearance) changes these values and redraws every screen.
const light = {
  bg: '#F3F4F6',
  card: '#FFFFFF',
  soft: '#F2F3F5', // light grey boxes inside cards
  solid: '#121212', // black buttons/cards that carry white text
  onSolidSoft: 'rgba(255,255,255,0.72)',
  ink: '#121212',
  inkSoft: '#3A3A3A',
  muted: '#9A9CA3',
  line: '#E6E7EB',
  border: 'rgba(0,0,0,0.14)',
  glass: 'rgba(255,255,255,0.78)', // see-through chip on a pastel card or photo
  overlay: 'rgba(255,255,255,0.75)',
  tabBar: 'rgba(255,255,255,0.96)',

  green: '#D7F5C6',
  greenDeep: '#7BC96A',
  blue: '#CFE6FB',
  blueDeep: '#7DB6EA',
  purple: '#DCD3FB',
  purpleDeep: '#A893F2',
  peach: '#FBD6C2',
  peachDeep: '#F29A6E',
  pink: '#FBDDE6',
  pinkDeep: '#EE8FAB',
  yellow: '#FBF1C4',
  yellowDeep: '#E8C84F',

  fit: '#4FAE5B',
  careful: '#E3A21A',
  avoid: '#E0533D',
  fitBg: '#E3F6E1',
  carefulBg: '#FCF1D6',
  avoidBg: '#FCE2DD',
};

const dark: typeof light = {
  bg: '#0F1012',
  card: '#1B1C20',
  soft: '#26282D',
  solid: '#34373F',
  onSolidSoft: 'rgba(255,255,255,0.72)',
  ink: '#F1F2F4',
  inkSoft: '#C7C9CF',
  muted: '#868991',
  line: '#2B2D33',
  border: 'rgba(255,255,255,0.16)',
  glass: 'rgba(15,16,18,0.62)',
  overlay: 'rgba(15,16,18,0.78)',
  tabBar: 'rgba(30,31,36,0.97)',

  green: '#1F3524',
  greenDeep: '#7BC96A',
  blue: '#1C2E40',
  blueDeep: '#7DB6EA',
  purple: '#2A2545',
  purpleDeep: '#A893F2',
  peach: '#3B2A21',
  peachDeep: '#F29A6E',
  pink: '#3B2330',
  pinkDeep: '#EE8FAB',
  yellow: '#37321E',
  yellowDeep: '#E8C84F',

  fit: '#62C46E',
  careful: '#EDB43A',
  avoid: '#F06A55',
  fitBg: '#1E3322',
  carefulBg: '#3A321C',
  avoidBg: '#40231F',
};

export const colors = { ...light };

export const pastel = {
  green: { bg: colors.green, deep: colors.greenDeep },
  blue: { bg: colors.blue, deep: colors.blueDeep },
  purple: { bg: colors.purple, deep: colors.purpleDeep },
  peach: { bg: colors.peach, deep: colors.peachDeep },
  pink: { bg: colors.pink, deep: colors.pinkDeep },
  yellow: { bg: colors.yellow, deep: colors.yellowDeep },
};

/** Puts the light or dark colours in place (called by lib/appearance.ts). */
export function applyColors(isDark: boolean) {
  Object.assign(colors, isDark ? dark : light);
  for (const k of Object.keys(pastel) as (keyof typeof pastel)[]) {
    pastel[k].bg = colors[k];
    pastel[k].deep = colors[`${k}Deep`];
  }
}

export type PastelName = keyof typeof pastel;

export const font = {
  regular: 'PlusJakartaSans_400Regular',
  medium: 'PlusJakartaSans_500Medium',
  semibold: 'PlusJakartaSans_600SemiBold',
  bold: 'PlusJakartaSans_700Bold',
  extrabold: 'PlusJakartaSans_800ExtraBold',
};

export const radius = { sm: 14, md: 22, lg: 28, xl: 36, pill: 999 };

export const shadow = {
  shadowColor: '#000',
  shadowOpacity: 0.06,
  shadowRadius: 16,
  shadowOffset: { width: 0, height: 6 },
  elevation: 3,
};
