create table public.sites (
  host text primary key,
  owner uuid not null references auth.users on delete cascade
);
create table public.ev (
  id bigint generated always as identity primary key,
  ts timestamptz not null default now(),
  site text not null references public.sites on delete cascade,
  sid text not null check (length(sid) between 8 and 40),
  type text not null check (type in ('view','exit','download')),
  path text not null check (length(path) between 1 and 300),
  referrer text not null default '' check (length(referrer) <= 200),
  campaign text not null default '' check (length(campaign) <= 200),
  paid boolean not null default false,
  browser text not null default '' check (length(browser) <= 30),
  device text not null default '' check (length(device) <= 30)
);
create index on public.ev (site, ts);

alter table public.sites enable row level security;
alter table public.ev enable row level security;
revoke all on public.sites, public.ev from anon, authenticated;
grant select on public.sites, public.ev to authenticated;
grant insert (site,sid,type,path,referrer,campaign,paid,browser,device) on public.ev to anon, authenticated;

create policy own_sites on public.sites for select to authenticated using (owner = (select auth.uid()));
create policy collect on public.ev for insert to anon, authenticated with check (true);
create policy own_events on public.ev for select to authenticated
  using (site in (select host from public.sites));

create function public.report(p_site text, p_days int) returns json
language sql stable security invoker set search_path = '' as $$
with e as (
  select * from public.ev
  where site = p_site and ts > now() - make_interval(days => least(greatest(p_days,1),395))
), v as (
  select sid, path,
    row_number() over (partition by sid order by id) as first,
    row_number() over (partition by sid order by id desc) as last
  from e where type = 'view'
), rows(ord, s, k) as (
  select 1, 'Afișări pe zile', ts::date::text from e where type='view'
  union all select 2, 'Pagini populare', path from e where type='view'
  union all select 3, 'Pagini de intrare', path from v where first=1
  union all select 4, 'Pagini de ieșire', path from v where last=1
  union all select 5, 'Trasee (pagini pe vizită)', string_agg(path, ' > ' order by id) from e where type='view' group by sid
  union all select 6, 'Surse', referrer from e where type='view'
  union all select 7, 'Campanii UTM', campaign from e where type='view'
  union all select 8, 'Trafic plătit', path from e where type='view' and paid
  union all select 9, 'Linkuri externe', path from e where type='exit'
  union all select 10, 'Descărcări', path from e where type='download'
  union all select 11, 'Browsere', browser from e where type='view'
  union all select 12, 'Dispozitive', device from e where type='view'
), counted as (
  select ord, s, k, count(*) n from rows where k <> '' group by ord, s, k
), ranked as (
  select *, row_number() over (partition by ord order by case when ord=1 then k end desc, n desc) r from counted
), sections as (
  select ord, s, json_agg(json_build_array(k, n) order by r) j from ranked
  where r <= case when ord=1 then 395 else 15 end group by ord, s
)
select coalesce(json_object_agg(s, j order by ord), '{}'::json) from sections
$$;
revoke execute on function public.report(text,int) from public, anon;
grant execute on function public.report(text,int) to authenticated;

-- După ce creezi utilizatorul (Authentication > Users), adaugă site-ul:
-- insert into public.sites values ('exemplu.ro', 'UUID-UL-UTILIZATORULUI');
-- Retenție, de rulat periodic:
-- delete from public.ev where ts < now() - interval '13 months';
