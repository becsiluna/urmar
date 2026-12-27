create table public.hits (
  bucket timestamptz not null,
  k text not null,
  n int not null default 1,
  primary key (bucket, k)
);
alter table public.hits enable row level security;
revoke all on public.hits from anon, authenticated;
grant select, insert, update, delete on public.hits to service_role;
grant insert on public.ev to service_role;

create function public.ingest(e jsonb, ip_key text) returns boolean
language plpgsql security invoker set search_path = '' as $$
declare
  b timestamptz := date_trunc('minute', now());
  c int;
begin
  insert into public.hits as h (bucket, k) values (b, 'ip:' || ip_key)
  on conflict (bucket, k) do update set n = h.n + 1 returning n into c;
  if c > 60 then return false; end if;           -- per IP / minut

  insert into public.hits as h (bucket, k) values (b, 'site:' || (e->>'site'))
  on conflict (bucket, k) do update set n = h.n + 1 returning n into c;
  if c > 3000 then return false; end if;         -- per site / minut

  insert into public.ev (site,sid,type,path,referrer,campaign,paid,browser,device)
  values (e->>'site', e->>'sid', e->>'type', e->>'path', e->>'referrer',
          e->>'campaign', (e->>'paid')::boolean, e->>'browser', e->>'device');

  if random() < 0.01 then
    delete from public.hits where bucket < now() - interval '1 hour';
  end if;
  return true;
end $$;
revoke execute on function public.ingest(jsonb,text) from public, anon, authenticated;
grant execute on function public.ingest(jsonb,text) to service_role;
