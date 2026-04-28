-- ════════════════════════════════════════════════════════════════════
--  Okuma Dedektifi — Seed 002: Character Items
--  17 items across 5 slots (hat, shirt, shoes, acc, bg)
--  Unlocked at increasing XP thresholds.
-- ════════════════════════════════════════════════════════════════════

begin;

insert into public.character_items (id, name, description, slot, rarity, unlock_xp, asset_path, display_order) values
  -- ── HATS ─────────────────────────────────────────────
  ('hat-none',        'Şapkasız',        'Doğal görünüm',                    'hat',   'common',     0,  'character/hat/none.svg',        0),
  ('hat-detective',   'Dedektif Şapkası','Klasik araştırmacı şapkası',       'hat',   'common',    50,  'character/hat/detective.svg',   1),
  ('hat-crown',       'Altın Taç',       'Bir krala (kraliçeye) yakışır',    'hat',   'rare',     400,  'character/hat/crown.svg',       2),
  ('hat-wizard',      'Sihirbaz Şapkası','Yıldızlı, mavi büyücü şapkası',    'hat',   'legendary',900,  'character/hat/wizard.svg',      3),

  -- ── SHIRTS ───────────────────────────────────────────
  ('shirt-default',   'Sade Tişört',     'Sarı tişört',                      'shirt', 'common',     0,  'character/shirt/default.svg',   0),
  ('shirt-bee',       'Arı Tişörtü',     'Sarı-siyah çizgili',               'shirt', 'common',   100,  'character/shirt/bee.svg',       1),
  ('shirt-rainbow',   'Gökkuşağı',       'Yedi renk',                        'shirt', 'rare',     350,  'character/shirt/rainbow.svg',   2),
  ('shirt-superhero', 'Süper Kahraman',  'Pelerinli, harf logolu',           'shirt', 'legendary',1100, 'character/shirt/superhero.svg', 3),

  -- ── SHOES ────────────────────────────────────────────
  ('shoes-default',   'Spor Ayakkabı',   'Beyaz, basit',                     'shoes', 'common',     0,  'character/shoes/default.svg',   0),
  ('shoes-rocket',    'Roket Ayakkabı',  'Gökyüzüne uçabilir',               'shoes', 'rare',     500,  'character/shoes/rocket.svg',    1),
  ('shoes-rainbow',   'Renkli Botlar',   'Her adımda iz bırakır',            'shoes', 'legendary',1500, 'character/shoes/rainbow.svg',   2),

  -- ── ACCESSORIES ──────────────────────────────────────
  ('acc-none',        'Aksesuarsız',     'Sade görünüm',                     'acc',   'common',     0,  'character/acc/none.svg',        0),
  ('acc-glasses',     'Gözlük',          'Akıllıca duruyor',                 'acc',   'common',    150,  'character/acc/glasses.svg',     1),
  ('acc-medal',       'Altın Madalya',   'Başarı için',                      'acc',   'rare',     650,  'character/acc/medal.svg',       2),

  -- ── BACKGROUNDS ──────────────────────────────────────
  ('bg-default',      'Sade Arka Plan',  'Pastel sarı',                      'bg',    'common',     0,  'character/bg/default.svg',      0),
  ('bg-library',      'Kütüphane',       'Kitaplarla dolu',                  'bg',    'rare',     300,  'character/bg/library.svg',      1),
  ('bg-galaxy',       'Galaksi',         'Yıldızlar arasında',               'bg',    'legendary',1200, 'character/bg/galaxy.svg',       2)
on conflict (id) do nothing;

-- Sanity:
-- select count(*) from public.character_items;  -- expect 17
-- select slot, count(*) from public.character_items group by slot order by slot;
--   acc:3, bg:3, hat:4, shirt:4, shoes:3

commit;
