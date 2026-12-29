begin;
create table public.prayer_diaries (
  owner uuid primary key references auth.users on delete cascade,
  diary jsonb not null check (jsonb_typeof(diary)='object' and octet_length(diary::text)<2000000)
);
alter table public.prayer_diaries enable row level security;
revoke all on public.prayer_diaries from anon, public, authenticated;
grant select,insert,update,delete on public.prayer_diaries to authenticated;
create policy personal_diary on public.prayer_diaries for all to authenticated
using ((select auth.uid())=owner) with check ((select auth.uid())=owner);
create table public.prayer_usage (
  owner uuid primary key references auth.users on delete cascade,
  day date not null,
  calls integer not null
);
alter table public.prayer_usage enable row level security;
revoke all on public.prayer_usage from anon, public, authenticated;
create function public.prayer_allow() returns boolean language plpgsql security definer set search_path='' as $$
declare n integer;
begin
  if auth.uid() is null then return false; end if;
  insert into public.prayer_usage as u values(auth.uid(),current_date,1)
  on conflict(owner) do update set day=current_date, calls=case when u.day=current_date then u.calls+1 else 1 end
  where u.day<>current_date or u.calls<100 returning calls into n;
  return n is not null;
end $$;
revoke execute on function public.prayer_allow() from public, anon;
grant execute on function public.prayer_allow() to authenticated;
commit;
