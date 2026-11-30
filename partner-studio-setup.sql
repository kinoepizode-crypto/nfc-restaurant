-- NFC SMART: сохранение сайтов партнёров в Supabase
alter table public.businesses
  add column if not exists partner_code text,
  add column if not exists business_type text,
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists page_design text not null default 'forest',
  add column if not exists page_sections jsonb not null default '[]'::jsonb;

create index if not exists businesses_partner_code_idx
  on public.businesses(partner_code);

create or replace function public.nfc_partner_create_business(
  p_code text,
  p_type text,
  p_name text,
  p_description text default null,
  p_phone text default null,
  p_address text default null,
  p_whatsapp text default null,
  p_instagram text default null,
  p_menu text default null,
  p_maps text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_slug text;
  v_id uuid;
  v_base text;
  v_try integer := 0;
begin
  if not public.nfc_validate_partner_code(upper(trim(p_code))) then
    raise exception 'Партнёрский код недействителен или отключён';
  end if;

  if nullif(trim(p_name), '') is null then
    raise exception 'Укажите название бизнеса';
  end if;

  v_base := trim(both '-' from regexp_replace(
    lower(trim(p_name)),
    '[^a-z0-9]+', '-', 'g'
  ));
  if v_base = '' then v_base := 'business'; end if;

  loop
    v_slug := v_base || '-' || lower(substr(encode(extensions.gen_random_bytes(5), 'hex'), 1, 8));
    exit when not exists(select 1 from public.businesses b where b.slug = v_slug);
    v_try := v_try + 1;
    if v_try > 10 then raise exception 'Не удалось создать уникальную ссылку'; end if;
  end loop;

  insert into public.businesses
    (name, slug, description, phone, address, whatsapp, instagram, menu_url, maps_url, partner_code, business_type)
  values
    (trim(p_name), v_slug, nullif(trim(p_description), ''),
     nullif(trim(p_phone), ''), nullif(trim(p_address), ''),
     nullif(trim(p_whatsapp), ''), nullif(trim(p_instagram), ''),
     nullif(trim(p_menu), ''), nullif(trim(p_maps), ''),
     upper(trim(p_code)), nullif(trim(p_type), ''))
  returning id into v_id;

  return jsonb_build_object(
    'id', v_id,
    'name', trim(p_name),
    'slug', v_slug,
    'url', 'https://nfc-restaurant-two.vercel.app/?slug=' || v_slug
  );
end;
$$;

create or replace function public.nfc_partner_list_businesses(p_code text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_result jsonb;
begin
  if not public.nfc_validate_partner_code(upper(trim(p_code))) then
    raise exception 'Партнёрский код недействителен или отключён';
  end if;

  select coalesce(jsonb_agg(
    jsonb_build_object(
      'id', b.id,
      'name', b.name,
      'slug', b.slug,
      'business_type', b.business_type,
      'created_at', b.created_at
    ) order by b.created_at desc
  ), '[]'::jsonb)
  into v_result
  from public.businesses b
  where b.partner_code = upper(trim(p_code));

  return v_result;
end;
$$;

revoke all on function public.nfc_partner_create_business(text,text,text,text,text,text,text,text,text,text) from public;
revoke all on function public.nfc_partner_list_businesses(text) from public;
grant execute on function public.nfc_partner_create_business(text,text,text,text,text,text,text,text,text,text) to anon, authenticated;
grant execute on function public.nfc_partner_list_businesses(text) to anon, authenticated;
