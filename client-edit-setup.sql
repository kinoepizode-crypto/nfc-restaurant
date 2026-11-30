-- NFC SMART: клиентское редактирование сайтов по личному коду
alter table public.businesses
  add column if not exists client_edit_code text;

create unique index if not exists businesses_client_edit_code_uidx
  on public.businesses(client_edit_code)
  where client_edit_code is not null;

create or replace function public.nfc_partner_create_business(
  p_code text, p_type text, p_name text,
  p_description text default null, p_phone text default null,
  p_address text default null, p_whatsapp text default null,
  p_instagram text default null, p_menu text default null,
  p_maps text default null
)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare v_slug text; v_id uuid; v_base text; v_edit text; v_try integer:=0;
begin
  if not public.nfc_validate_partner_code(upper(trim(p_code))) then
    raise exception 'Партнёрский код недействителен или отключён';
  end if;
  if nullif(trim(p_name),'') is null then raise exception 'Укажите название бизнеса'; end if;
  v_base:=trim(both '-' from regexp_replace(lower(trim(p_name)),'[^a-z0-9]+','-','g'));
  if v_base='' then v_base:='business'; end if;
  loop
    v_slug:=v_base||'-'||lower(substr(encode(extensions.gen_random_bytes(5),'hex'),1,8));
    exit when not exists(select 1 from public.businesses b where b.slug=v_slug);
    v_try:=v_try+1; if v_try>10 then raise exception 'Не удалось создать уникальную ссылку'; end if;
  end loop;
  v_edit:=upper(substr(encode(extensions.gen_random_bytes(8),'hex'),1,12));
  insert into public.businesses
    (name,slug,description,phone,address,whatsapp,instagram,menu_url,maps_url,partner_code,business_type,client_edit_code)
  values
    (trim(p_name),v_slug,nullif(trim(p_description),''),nullif(trim(p_phone),''),nullif(trim(p_address),''),
     nullif(trim(p_whatsapp),''),nullif(trim(p_instagram),''),nullif(trim(p_menu),''),nullif(trim(p_maps),''),
     upper(trim(p_code)),nullif(trim(p_type),''),v_edit)
  returning id into v_id;
  return jsonb_build_object('id',v_id,'name',trim(p_name),'slug',v_slug,'edit_code',v_edit,
    'url','https://nfc-restaurant-two.vercel.app/?slug='||v_slug);
end; $$;

create or replace function public.nfc_partner_list_businesses(p_code text)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare v_result jsonb;
begin
  if not public.nfc_validate_partner_code(upper(trim(p_code))) then
    raise exception 'Партнёрский код недействителен или отключён';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
    'id',b.id,'name',b.name,'slug',b.slug,'business_type',b.business_type,
    'created_at',b.created_at,'edit_code',b.client_edit_code
  ) order by b.created_at desc),'[]'::jsonb)
  into v_result from public.businesses b where b.partner_code=upper(trim(p_code));
  return v_result;
end; $$;

create or replace function public.nfc_client_get_business(p_code text)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare v jsonb;
begin
  select jsonb_build_object(
    'name',name,'description',description,'phone',phone,'address',address,
    'whatsapp',whatsapp,'instagram',instagram,'menu_url',menu_url,'maps_url',maps_url,
    'business_type',business_type
  ) into v from public.businesses where client_edit_code=upper(trim(p_code));
  if v is null then raise exception 'Код редактирования неверный'; end if;
  return v;
end; $$;

create or replace function public.nfc_client_update_business(p_code text,p_data jsonb)
returns boolean language plpgsql security definer set search_path=public
as $$
declare v_id uuid;
begin
  select id into v_id from public.businesses
    where client_edit_code=upper(trim(p_code)) for update;
  if v_id is null then raise exception 'Код редактирования неверный'; end if;
  update public.businesses set
    name=coalesce(nullif(trim(p_data->>'name'),''),name),
    description=nullif(trim(coalesce(p_data->>'description','')),''),
    phone=nullif(trim(coalesce(p_data->>'phone','')),''),
    address=nullif(trim(coalesce(p_data->>'address','')),''),
    whatsapp=nullif(trim(coalesce(p_data->>'whatsapp','')),''),
    instagram=nullif(trim(coalesce(p_data->>'instagram','')),''),
    menu_url=nullif(trim(coalesce(p_data->>'menu_url','')),''),
    maps_url=nullif(trim(coalesce(p_data->>'maps_url','')),'')
  where id=v_id;
  return true;
end; $$;

revoke all on function public.nfc_client_get_business(text) from public;
revoke all on function public.nfc_client_update_business(text,jsonb) from public;
grant execute on function public.nfc_client_get_business(text) to anon,authenticated;
grant execute on function public.nfc_client_update_business(text,jsonb) to anon,authenticated;
