-- Apply only to the dedicated Mobio Utility project/staging, never the legacy consumer database.
begin;
create table public.mobio_utility_posts (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  country text not null check (country in (
    'DZ','AO','BJ','BW','BF','BI','CV','CM','CF','TD','KM','CG','CD','CI','DJ','EG',
    'GQ','ER','SZ','ET','GA','GM','GH','GN','GW','KE','LS','LR','LY','MG','MW','ML',
    'MR','MU','MA','MZ','NA','NE','NG','RW','ST','SN','SC','SL','SO','ZA','SS','SD',
    'TZ','TG','TN','UG','ZM','ZW')),
  kind text not null check (kind in ('offer','request')),
  driver_mode text check (driver_mode in ('regular','oneOff')),
  origin text not null check (char_length(btrim(origin)) between 1 and 80),
  destination text not null check (char_length(btrim(destination)) between 1 and 80),
  departure_at timestamptz not null,
  whatsapp text not null check (whatsapp ~ '^\+[1-9][0-9]{6,14}$'),
  status text not null default 'open' check (status in ('open','withdrawn')),
  created_at timestamptz not null default now(),
  check ((kind = 'offer') = (driver_mode is not null))
);
create index mobio_utility_open_by_country
  on public.mobio_utility_posts(country, departure_at) where status='open';
create index mobio_utility_owner on public.mobio_utility_posts(owner_id, country);
alter table public.mobio_utility_posts enable row level security;
revoke all on public.mobio_utility_posts from public, anon, authenticated;
grant select (id,country,kind,driver_mode,origin,destination,departure_at,whatsapp,status)
  on public.mobio_utility_posts to authenticated;
grant insert (country,kind,driver_mode,origin,destination,departure_at,whatsapp)
  on public.mobio_utility_posts to authenticated;
create policy utility_read_open on public.mobio_utility_posts for select to authenticated
using ((auth.jwt()->>'is_anonymous') = 'true' and status='open' and departure_at > now());
create policy utility_publish_self on public.mobio_utility_posts for insert to authenticated
with check ((auth.jwt()->>'is_anonymous') = 'true'
  and owner_id = (select auth.uid()) and status = 'open'
  and departure_at > now() and departure_at <= now() + interval '31 days');

create function public.mobio_utility_my_posts(selected_country text)
returns table(id uuid,kind text,driver_mode text,origin text,destination text,departure_at timestamptz,whatsapp text)
language sql stable security definer set search_path = '' as $$
  select p.id,p.kind,p.driver_mode,p.origin,p.destination,p.departure_at,p.whatsapp
  from public.mobio_utility_posts p
  where (auth.jwt()->>'is_anonymous')='true' and p.owner_id=(select auth.uid())
    and p.country=selected_country and p.status='open' and p.departure_at > now()
  order by p.departure_at limit 50;
$$;
create function public.mobio_utility_withdraw(post_id uuid)
returns boolean language plpgsql security definer set search_path = '' as $$
begin
  if (auth.jwt()->>'is_anonymous') is distinct from 'true' or (select auth.uid()) is null then
    return false;
  end if;
  update public.mobio_utility_posts set status='withdrawn'
    where id=post_id and owner_id=(select auth.uid()) and status='open';
  if found then
    return true;
  end if;
  -- Confirm the same owner's committed outcome after a lost response.
  -- A different owner and an unknown ID are indistinguishable.
  return exists (
    select 1 from public.mobio_utility_posts p
    where p.id=post_id and p.owner_id=(select auth.uid()) and p.status='withdrawn'
  );
end;
$$;
-- One client-generated identity for one publish intent. An exact retry
-- confirms the original result without changing its contents or status.
create function public.mobio_utility_publish(
  post_id uuid, expected_actor uuid, selected_country text, post_kind text, post_driver_mode text,
  post_origin text, post_destination text, post_departure timestamptz, post_whatsapp text
)
returns boolean language plpgsql security definer set search_path = '' as $$
declare actor uuid := (select auth.uid());
begin
  if (auth.jwt()->>'is_anonymous') is distinct from 'true' or actor is null
    or actor is distinct from expected_actor or post_id is null then
    return false;
  end if;
  if post_departure > now() and post_departure <= now() + interval '31 days' then
    insert into public.mobio_utility_posts
      (id,owner_id,country,kind,driver_mode,origin,destination,departure_at,whatsapp)
    values (post_id,actor,selected_country,post_kind,post_driver_mode,
      post_origin,post_destination,post_departure,post_whatsapp)
    on conflict (id) do nothing;
    if found then return true; end if;
  end if;
  return exists (
    select 1 from public.mobio_utility_posts p
    where p.id=post_id and p.owner_id=actor and p.country=selected_country
      and p.kind=post_kind and p.driver_mode is not distinct from post_driver_mode
      and p.origin=post_origin and p.destination=post_destination
      and p.departure_at=post_departure and p.whatsapp=post_whatsapp
  );
end;
$$;
revoke all on function public.mobio_utility_publish(uuid,uuid,text,text,text,text,text,timestamptz,text) from public, anon, authenticated;
grant execute on function public.mobio_utility_publish(uuid,uuid,text,text,text,text,text,timestamptz,text) to authenticated;
revoke all on function public.mobio_utility_my_posts(text) from public, anon, authenticated;
revoke all on function public.mobio_utility_withdraw(uuid) from public, anon, authenticated;
grant execute on function public.mobio_utility_my_posts(text), public.mobio_utility_withdraw(uuid) to authenticated;
commit;
