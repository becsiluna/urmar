-- Rulează o singură dată, după ratelimit.sql.
alter table public.ev add column country text not null default '' check (country ~ '^([A-Z]{2})?$');

create or replace function public.ingest(e jsonb, ip_key text) returns boolean
language plpgsql security invoker set search_path = '' as $$
declare
  b timestamptz := date_trunc('minute', now());
  c int;
begin
  insert into public.hits as h (bucket, k) values (b, 'ip:' || ip_key)
  on conflict (bucket, k) do update set n = h.n + 1 returning n into c;
  if c > 60 then return false; end if;

  -- O sesiune cu peste 20 de evenimente pe minut nu se comportă ca un om.
  insert into public.hits as h (bucket, k) values (b, 'sid:' || (e->>'sid'))
  on conflict (bucket, k) do update set n = h.n + 1 returning n into c;
  if c > 20 then return false; end if;

  insert into public.hits as h (bucket, k) values (b, 'site:' || (e->>'site'))
  on conflict (bucket, k) do update set n = h.n + 1 returning n into c;
  if c > 3000 then return false; end if;

  insert into public.ev (site,sid,type,path,referrer,campaign,paid,browser,device,country)
  values (e->>'site', e->>'sid', e->>'type', e->>'path', e->>'referrer', e->>'campaign',
          (e->>'paid')::boolean, e->>'browser', e->>'device', coalesce(e->>'country',''));

  if random() < 0.01 then
    delete from public.hits where bucket < now() - interval '1 hour';
  end if;
  return true;
end $$;

create function public.countries(p_site text, p_days int) returns json
language sql stable security invoker set search_path = '' as $$
  select coalesce(json_agg(json_build_array(country, n) order by n desc), '[]'::json) from (
    select country, count(*) n from public.ev
    where site = p_site and type = 'view' and country <> ''
      and ts > now() - make_interval(days => least(greatest(p_days,1),395))
    group by country
  ) t
$$;
revoke execute on function public.countries(text,int) from public, anon;
grant execute on function public.countries(text,int) to authenticated;
