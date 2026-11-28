-- NFC SMART: поля конструктора сайта
ALTER TABLE public.businesses
  ADD COLUMN IF NOT EXISTS page_design text NOT NULL DEFAULT 'forest',
  ADD COLUMN IF NOT EXISTS page_sections jsonb NOT NULL DEFAULT '[]'::jsonb;
