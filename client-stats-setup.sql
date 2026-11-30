-- Статистика посещений в кабинете владельца, созданного партнёром
create or replace function public.nfc_client_get_stats(p_code text)
returns jsonb
language plpgsql
security definer
set search_path=public
as $$
declare
  v_business_id uuid;
  v_start timestamptz;
  v_end timestamptz;
  v_total bigint;
  v_today bigint;
begin
  select id into v_business_id
  from public.businesses
  where client_edit_code=upper(trim(coalesce(p_code,'')));

  if v_business_id is null then
    raise exception 'Код редактирования неверный';
  end if;

  v_start := date_trunc('day', now() at time zone 'Asia/Bishkek') at time zone 'Asia/Bishkek';
  v_end := v_start + interval '1 day';

  select count(*),
         count(*) filter (where created_at >= v_start and created_at < v_end)
    into v_total, v_today
  from public.visits
  where business_id=v_business_id;

  return jsonb_build_object(
    'total', coalesce(v_total,0),
    'today', coalesce(v_today,0)
  );
end;
$$;

revoke all on function public.nfc_client_get_stats(text) from public;
grant execute on function public.nfc_client_get_stats(text) to anon, authenticated;
notify pgrst, 'reload schema';
