create table if not exists public.nfc_partner_codes (
 id bigint generated always as identity primary key, code text unique not null,
 partner_name text not null default '', active boolean not null default true,
 created_at timestamptz not null default now());
alter table public.nfc_partner_codes enable row level security;
revoke all on public.nfc_partner_codes from anon, authenticated;
create or replace function public.nfc_validate_partner_code(p_code text)
returns boolean language sql security definer set search_path=public
as $$ select exists(select 1 from public.nfc_partner_codes where code=upper(trim(p_code)) and active=true); $$;
revoke all on function public.nfc_validate_partner_code(text) from public;
grant execute on function public.nfc_validate_partner_code(text) to anon, authenticated;
-- To add a code: insert into public.nfc_partner_codes(code,partner_name) values ('PARTNER-001','Name');
-- To disable: update public.nfc_partner_codes set active=false where code='PARTNER-001';