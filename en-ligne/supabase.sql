-- Balade : à coller une seule fois dans Supabase > SQL Editor > New query > Run
-- Crée les tables, les fonctions et le stockage des photos/audios.

create extension if not exists pgcrypto;

-- Une carte = une balade. write_key permet d'ajouter des photos ; elle n'est jamais lisible publiquement.
create table if not exists public.maps (
  id         text primary key default substr(replace(gen_random_uuid()::text, '-', ''), 1, 12),
  name       text not null default 'Ma balade' check (length(name) <= 80),
  write_key  text not null default encode(gen_random_bytes(18), 'hex'),
  created_at timestamptz not null default now()
);

create table if not exists public.points (
  id          uuid primary key default gen_random_uuid(),
  map_id      text not null references public.maps(id) on delete cascade,
  lat         double precision not null check (lat between -90 and 90),
  lng         double precision not null check (lng between -180 and 180),
  acc         real,
  src         text,
  taken_at    timestamptz not null default now(),
  text        text not null default '' check (length(text) <= 5000),
  thumb       text check (length(thumb) <= 60000),
  photo_path  text not null,
  audio_path  text,
  created_at  timestamptz not null default now()
);
create index if not exists points_map_idx on public.points(map_id);

-- Aucun accès direct aux tables : tout passe par les fonctions ci-dessous.
alter table public.maps   enable row level security;
alter table public.points enable row level security;

create or replace function public.create_map(p_name text)
returns json language sql security definer set search_path = public as $$
  insert into maps(name) values (coalesce(nullif(trim(p_name), ''), 'Ma balade'))
  returning json_build_object('id', id, 'name', name, 'key', write_key);
$$;

create or replace function public.get_map(p_id text)
returns json language sql stable security definer set search_path = public as $$
  select json_build_object(
    'id', m.id, 'name', m.name,
    'points', coalesce((
      select json_agg(json_build_object(
        'id', p.id, 'lat', p.lat, 'lng', p.lng, 'acc', p.acc, 'src', p.src,
        'taken_at', p.taken_at, 'text', p.text, 'thumb', p.thumb,
        'photo_path', p.photo_path, 'audio_path', p.audio_path) order by p.taken_at)
      from points p where p.map_id = m.id), '[]'::json))
  from maps m where m.id = p_id;
$$;

create or replace function public.check_key(p_map text, p_key text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from maps where id = p_map and write_key = p_key);
$$;

create or replace function public.save_point(p_map text, p_key text, p jsonb)
returns uuid language plpgsql security definer set search_path = public as $$
declare v uuid;
begin
  if not exists(select 1 from maps where id = p_map and write_key = p_key) then
    raise exception 'Clé de carte invalide';
  end if;
  insert into points(id, map_id, lat, lng, acc, src, taken_at, text, thumb, photo_path, audio_path)
  values (
    coalesce((p->>'id')::uuid, gen_random_uuid()), p_map,
    (p->>'lat')::float8, (p->>'lng')::float8, (p->>'acc')::real, p->>'src',
    coalesce((p->>'taken_at')::timestamptz, now()), coalesce(p->>'text', ''),
    p->>'thumb', p->>'photo_path', p->>'audio_path')
  on conflict (id) do update set
    lat = excluded.lat, lng = excluded.lng, acc = excluded.acc, src = excluded.src,
    text = excluded.text, audio_path = excluded.audio_path
    where points.map_id = p_map
  returning id into v;
  if v is null then raise exception 'Point introuvable sur cette carte'; end if;
  return v;
end $$;

create or replace function public.delete_point(p_map text, p_key text, p_id uuid)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  if not exists(select 1 from maps where id = p_map and write_key = p_key) then
    raise exception 'Clé de carte invalide';
  end if;
  delete from points where id = p_id and map_id = p_map;
  return found;
end $$;

create or replace function public.rename_map(p_map text, p_key text, p_name text)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  update maps set name = coalesce(nullif(trim(p_name), ''), name)
  where id = p_map and write_key = p_key;
  return found;
end $$;

revoke all on function public.create_map(text), public.get_map(text), public.check_key(text, text),
  public.save_point(text, text, jsonb), public.delete_point(text, text, uuid),
  public.rename_map(text, text, text) from public;
grant execute on function public.create_map(text), public.get_map(text), public.check_key(text, text),
  public.save_point(text, text, jsonb), public.delete_point(text, text, uuid),
  public.rename_map(text, text, text) to anon, authenticated;

-- Stockage des photos et audios : lecture publique par lien direct, envoi autorisé, pas de listing.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('balade', 'balade', true, 10485760, array['image/*', 'audio/*'])
on conflict (id) do nothing;

drop policy if exists "balade envoi" on storage.objects;
create policy "balade envoi" on storage.objects
  for insert to anon, authenticated with check (bucket_id = 'balade');
