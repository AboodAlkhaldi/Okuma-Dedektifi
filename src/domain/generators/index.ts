// Utility functions shared by all generators

// Fisher-Yates shuffle — pure, no mutation of original
export function shuffle<T>(arr: T[]): T[] {
  const a = [...arr]
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]]
  }
  return a
}

// Pick N random items from array
export function pickRandom<T>(arr: T[], n: number): T[] {
  return shuffle(arr).slice(0, n)
}

// Generate 4 options: 1 correct + 3 distractors
export function makeOptions(correct: string, pool: string[]): string[] {
  const distractors = shuffle(pool.filter(p => p !== correct)).slice(0, 3)
  return shuffle([correct, ...distractors])
}

// Generate unique ID for question
export function qid(prefix: string, index: number): string {
  return `${prefix}_${index}_${Date.now()}`
}

// Re-export all generators
export { genGorselAlgi } from './gen-gorsel-algi'
export { genKesfet }     from './gen-kesfet'
export { genTani }       from './gen-tani'
export { genKategori }   from './gen-kategori'
export { genHarf }       from './gen-harf'
export { genAyirtEtme }  from './gen-ayirt-etme'
export { genHeceBirlestir } from './gen-hece-birlestir'
export { genHeceC }      from './gen-hece-c'
export { genHecele }     from './gen-hecele'
export { genSonHece }    from './gen-son-hece'
export { genUzunKelime } from './gen-uzun-kelime'
export { genKelimeDizisi } from './gen-kelime-dizisi'
export { genSiraliHatirla } from './gen-sirali-hatirla'
export { genHarfBirlestir } from './gen-harf-birlestir'
export { genUyak }       from './gen-uyak'
export { genIlkSes }     from './gen-ilk-ses'
export { genSonSes }     from './gen-son-ses'
export { genTamamla }    from './gen-tamamla'
export { genTamamlaBastan } from './gen-tamamla-bastan'
export { genUyakUretim } from './gen-uyak-uretim'
export { genFonemSilme } from './gen-fonem-silme'
export { genIlkHeceSilme } from './gen-ilk-hece-silme'
export { genSonHeceSilme } from './gen-son-hece-silme'
export { genRan }        from './gen-ran'
