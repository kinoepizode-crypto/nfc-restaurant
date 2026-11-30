-- NFC SMART: расширенный кабинет клиента
-- Добавляет те же основные настройки, что доступны в кабинете владельца.

alter table public.businesses
  add column if not exists wifi_name text,
  add column if not exists wifi_password text,
  add column if not exists category text,
  add column if not exists logo_url text,
  add column if not exists cover_url text,
  add column if not exists two_gis_url text,
  add column if not exists reviews_url text,
  add column if not exists page_design text not null default 'forest',
  add column if not exists page_sections jsonb not null default '[]'::jsonb;

create or replace function public.nfc_client_get_business(p_code text)
returns jsonb
language plpgsql
security definer
set search_path=public
as $$
declare v jsonb;
begin
  select jsonb_build_object(
    'name',b.name,
    'slug',b.slug,
    'description',b.description,
    'phone',b.phone,
    'address',b.address,
    'whatsapp',b.whatsapp,
    'instagram',b.instagram,
    'menu_url',b.menu_url,
    'maps_url',b.maps_url,
    'two_gis_url',b.two_gis_url,
    'reviews_url',b.reviews_url,
    'wifi_name',b.wifi_name,
    'wifi_password',b.wifi_password,
    'category',b.category,
    'logo_url',b.logo_url,
    'cover_url',b.cover_url,
    'page_design',b.page_design,
    'page_sections',b.page_sections
  )
  into v
  from public.businesses b
  where b.client_edit_code=upper(trim(p_code));

  if v is null then
    raise exception 'Код редактирования неверный';
  end if;
  return v;
end;
$$;

create or replace function public.nfc_client_update_business(p_code text,p_data jsonb)
returns boolean
language plpgsql
security definer
set search_path=public
as $$
declare v_id uuid;
begin
  select id into v_id
  from public.businesses
  where client_edit_code=upper(trim(p_code))
  for update;

  if v_id is null then
    raise exception 'Код редактирования неверный';
  end if;

  update public.businesses set
    name=coalesce(nullif(trim(p_data->>'name'),''),name),
    description=nullif(trim(coalesce(p_data->>'description','')),''),
    phone=nullif(trim(coalesce(p_data->>'phone','')),''),
    address=nullif(trim(coalesce(p_data->>'address','')),''),
    whatsapp=nullif(trim(coalesce(p_data->>'whatsapp','')),''),
    instagram=nullif(trim(coalesce(p_data->>'instagram','')),''),
    menu_url=nullif(trim(coalesce(p_data->>'menu_url','')),''),
    maps_url=nullif(trim(coalesce(p_data->>'maps_url','')),''),
    two_gis_url=nullif(trim(coalesce(p_data->>'two_gis_url','')),''),
    reviews_url=nullif(trim(coalesce(p_data->>'reviews_url','')),''),
    wifi_name=nullif(trim(coalesce(p_data->>'wifi_name','')),''),
    wifi_password=nullif(trim(coalesce(p_data->>'wifi_password','')),''),
    category=nullif(trim(coalesce(p_data->>'category','')),''),
    logo_url=nullif(trim(coalesce(p_data->>'logo_url','')),''),
    cover_url=nullif(trim(coalesce(p_data->>'cover_url','')),''),
    page_design=coalesce(nullif(trim(p_data->>'page_design'),''),'forest'),
    page_sections=case
      when jsonb_typeof(p_data->'page_sections')='array' then p_data->'page_sections'
      else page_sections
    end
  where id=v_id;

  return true;
end;
$$;

revoke all on function public.nfc_client_get_business(text) from public;
revoke all on function public.nfc_client_update_business(text,jsonb) from public;
grant execute on function public.nfc_client_get_business(text) to anon,authenticated;
grant execute on function public.nfc_client_update_business(text,jsonb) to anon,authenticated;

-- Жалобы клиентов в кабинете по личному коду владельца
create or replace function public.nfc_client_get_feedback(p_code text)
returns jsonb
language plpgsql
security definer
set search_path=public
as $$
declare v_business_id uuid; v_result jsonb;
begin
  select id into v_business_id
  from public.businesses
  where client_edit_code=upper(trim(p_code));

  if v_business_id is null then
    raise exception 'Код редактирования неверный';
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id',f.id,
    'rating',f.rating,
    'message',f.message,
    'status',f.status,
    'created_at',f.created_at
  ) order by f.created_at desc),'[]'::jsonb)
  into v_result
  from public.feedback f
  where f.business_id=v_business_id
    and f.rating between 1 and 3;

  return v_result;
end;
$$;

create or replace function public.nfc_client_mark_feedback_processed(p_code text,p_feedback_id text)
returns boolean
language plpgsql
security definer
set search_path=public
as $$
declare v_business_id uuid;
begin
  select id into v_business_id
  from public.businesses
  where client_edit_code=upper(trim(p_code));

  if v_business_id is null then
    raise exception 'Код редактирования неверный';
  end if;

  update public.feedback
  set status='processed'
  where id::text=p_feedback_id
    and business_id=v_business_id
    and rating between 1 and 3;

  if not found then
    raise exception 'Жалоба не найдена';
  end if;
  return true;
end;
$$;

revoke all on function public.nfc_client_get_feedback(text) from public;
revoke all on function public.nfc_client_mark_feedback_processed(text,text) from public;
grant execute on function public.nfc_client_get_feedback(text) to anon,authenticated;
grant execute on function public.nfc_client_mark_feedback_processed(text,text) to anon,authenticated;

notify pgrst, 'reload schema';
