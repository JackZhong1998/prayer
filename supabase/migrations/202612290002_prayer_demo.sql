-- Only hashed, expiring capabilities. No access to user journals.
create schema if not exists prayer_internal;
revoke all on schema prayer_internal from public, anon, authenticated;
create table prayer_internal.demo_passes (
  fingerprint text primary key,
  expires_at timestamptz not null,
  remaining integer not null check (remaining >= 0)
);
alter table prayer_internal.demo_passes enable row level security;
create function public.prayer_demo_allow(passcode text) returns boolean
language plpgsql security definer set search_path='' as $$
begin
  if passcode is null or length(passcode) <> 64 then return false; end if;
  update prayer_internal.demo_passes set remaining=remaining-1
    where fingerprint=encode(sha256(convert_to(passcode,'UTF8')),'hex')
      and expires_at>now() and remaining>0;
  return found;
end $$;
revoke all on function public.prayer_demo_allow(text) from public, authenticated;
grant execute on function public.prayer_demo_allow(text) to anon;
