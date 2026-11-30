-- TAPGO: статистика посещений в кабинете партнёра
-- Запустите этот файл один раз в Supabase SQL Editor.

create or replace function public.nfc_partner_business_stats(
  p_code text,
  p_business_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_code text := upper(trim(coalesce(p_code, '')));
  v_start timestamptz;
  v_end timestamptz;
  v_total bigint;
  v_today bigint;
begin
  if not public.nfc_validate_partner_code(v_code) then
    raise exception 'Партнёрский код недействителен или отключён';
  end if;

  if not exists (
    select 1
    from public.businesses b
    where b.id = p_business_id
      and b.partner_code = v_code
  ) then
    raise exception 'Нет доступа к статистике этого сайта';
  end if;

  v_start := date_trunc('day', now() at time zone 'Asia/Bishkek') at time zone 'Asia/Bishkek';
  v_end := v_start + interval '1 day';

  select count(*),
         count(*) filter (where v.created_at >= v_start and v.created_at < v_end)
    into v_total, v_today
  from public.visits v
  where v.business_id = p_business_id;

  return jsonb_build_object(
    'total', coalesce(v_total, 0),
    'today', coalesce(v_today, 0)
  );
end;
$$;

revoke all on function public.nfc_partner_business_stats(text, uuid) from public;
grant execute on function public.nfc_partner_business_stats(text, uuid) to anon, authenticated;
