-- ============================================================
-- 크리스마스 트리 카드 (Supabase 버전) — 1단계 설정 SQL
-- 새 Supabase 프로젝트의 SQL Editor에 통째로 붙여 넣고 Run 한 번.
-- 여러 번 실행해도 안전하게 만들었다 (if not exists / create or replace).
-- 구조: 카드 보관함은 잠그고, 모든 읽기·쓰기는 "경비실 함수"로만 한다.
-- ============================================================

-- 0) 비밀번호 암호화 도구 (Supabase 기본 제공, extensions 칸에 설치)
create extension if not exists pgcrypto with schema extensions;

-- 1) 카드 보관함 ------------------------------------------------
create table if not exists public.cards (
  id            uuid primary key default gen_random_uuid(),
  author_name   text not null check (char_length(author_name) between 1 and 30),
  password_hash text not null,                       -- 절대 밖으로 내보내지 않는다
  ornament_type text not null check (char_length(ornament_type) between 1 and 30),
  position_x    double precision,
  position_y    double precision,
  card_type     text not null default 'normal' check (card_type in ('normal', 'url')),
  url           text check (url is null or (char_length(url) <= 500 and url ~* '^https?://')),
  card_data     jsonb not null default '{}'::jsonb
                check (octet_length(card_data::text) <= 30000),
  failed_count  int not null default 0,              -- 비밀번호 틀린 횟수
  locked_until  timestamptz,                         -- 5번 틀리면 10분 잠금
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  check (card_type = 'url' or url is null),
  check (card_type <> 'url' or url is not null)
);

create index if not exists cards_created_at_idx on public.cards (created_at desc);
create index if not exists cards_author_idx on public.cards (lower(author_name));

-- 2) 잠그기: 브라우저(anon/authenticated)는 보관함을 직접 못 연다
alter table public.cards enable row level security;      -- 규칙(정책)을 일부러 하나도 안 만든다
revoke all on public.cards from anon, authenticated;

-- 3) 내부용: 비밀번호 확인 (밖에서 호출 불가) ---------------------
create or replace function public._check_password(p_id uuid, p_password text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.cards%rowtype;
begin
  select * into c from public.cards where id = p_id for update;
  if not found then
    return 'notfound';
  end if;

  if c.locked_until is not null and c.locked_until > now() then
    return 'locked';
  end if;

  if c.password_hash = extensions.crypt(coalesce(p_password, ''), c.password_hash) then
    update public.cards set failed_count = 0, locked_until = null where id = p_id;
    return 'ok';
  end if;

  if c.failed_count + 1 >= 5 then
    update public.cards
       set failed_count = 0, locked_until = now() + interval '10 minutes'
     where id = p_id;
  else
    update public.cards set failed_count = c.failed_count + 1 where id = p_id;
  end if;
  return 'wrong';
end;
$$;

-- 4) 읽기 창구 (비밀번호·잠금 정보는 절대 안 내려간다) ------------
-- 트리/목록용: 카드 내용(card_data)은 빼고 가볍게. 한 번에 최대 50장.
create or replace function public.list_cards(p_limit int default 10, p_offset int default 0)
returns table (
  id uuid, author_name text, ornament_type text,
  position_x double precision, position_y double precision,
  card_type text, url text, created_at timestamptz, total bigint
)
language sql
stable
security definer
set search_path = ''
as $$
  select c.id, c.author_name, c.ornament_type, c.position_x, c.position_y,
         c.card_type, c.url, c.created_at, count(*) over () as total
    from public.cards c
   order by c.created_at desc
   limit least(greatest(coalesce(p_limit, 10), 1), 50)
  offset greatest(coalesce(p_offset, 0), 0);
$$;

-- 카드 하나 열기 (내용 포함)
create or replace function public.get_card(p_id uuid)
returns table (
  id uuid, author_name text, ornament_type text,
  position_x double precision, position_y double precision,
  card_type text, url text, card_data jsonb,
  created_at timestamptz, updated_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select c.id, c.author_name, c.ornament_type, c.position_x, c.position_y,
         c.card_type, c.url, c.card_data, c.created_at, c.updated_at
    from public.cards c
   where c.id = p_id;
$$;

-- "내 카드 관리": 작성자 이름으로 찾기 (최대 50장)
create or replace function public.find_cards_by_author(p_name text)
returns table (
  id uuid, author_name text, ornament_type text,
  card_type text, url text, created_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select c.id, c.author_name, c.ornament_type, c.card_type, c.url, c.created_at
    from public.cards c
   where lower(c.author_name) = lower(btrim(coalesce(p_name, '')))
   order by c.created_at desc
   limit 50;
$$;

-- 5) 쓰기 창구 (비밀번호는 여기서 확인한다) ---------------------
create or replace function public.create_card(
  p_author_name   text,
  p_password      text,
  p_ornament_type text,
  p_position_x    double precision,
  p_position_y    double precision,
  p_card_type     text,
  p_url           text,
  p_card_data     jsonb
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
begin
  if p_password is null or char_length(p_password) < 4 or char_length(p_password) > 50 then
    raise exception 'password must be 4 to 50 characters';
  end if;

  insert into public.cards
    (author_name, password_hash, ornament_type, position_x, position_y,
     card_type, url, card_data)
  values
    (btrim(p_author_name), extensions.crypt(p_password, extensions.gen_salt('bf')),
     p_ornament_type, p_position_x, p_position_y,
     coalesce(p_card_type, 'normal'),
     case when p_card_type = 'url' then p_url else null end,
     coalesce(p_card_data, '{}'::jsonb))
  returning id into v_id;

  return v_id;
end;
$$;

-- 비밀번호 확인만 하고 싶을 때 ('ok' / 'wrong' / 'locked' / 'notfound')
create or replace function public.verify_card_password(p_id uuid, p_password text)
returns text
language sql
security definer
set search_path = ''
as $$
  select public._check_password(p_id, p_password);
$$;

-- 카드 고치기 (이름·비밀번호는 못 바꾼다)
create or replace function public.update_card(
  p_id            uuid,
  p_password      text,
  p_ornament_type text,
  p_card_type     text,
  p_url           text,
  p_card_data     jsonb
)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_status text;
begin
  v_status := public._check_password(p_id, p_password);
  if v_status <> 'ok' then
    return v_status;
  end if;

  update public.cards
     set ornament_type = p_ornament_type,
         card_type     = coalesce(p_card_type, 'normal'),
         url           = case when p_card_type = 'url' then p_url else null end,
         card_data     = coalesce(p_card_data, '{}'::jsonb),
         updated_at    = now()
   where id = p_id;
  return 'ok';
end;
$$;

-- 카드 지우기
create or replace function public.delete_card(p_id uuid, p_password text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_status text;
begin
  v_status := public._check_password(p_id, p_password);
  if v_status = 'ok' then
    delete from public.cards where id = p_id;
  end if;
  return v_status;
end;
$$;

-- 6) 누가 어떤 함수를 부를 수 있나 -------------------------------
revoke execute on function public._check_password(uuid, text) from public, anon, authenticated;

revoke execute on function public.list_cards(int, int) from public;
revoke execute on function public.get_card(uuid) from public;
revoke execute on function public.find_cards_by_author(text) from public;
revoke execute on function public.create_card(text, text, text, double precision, double precision, text, text, jsonb) from public;
revoke execute on function public.verify_card_password(uuid, text) from public;
revoke execute on function public.update_card(uuid, text, text, text, text, jsonb) from public;
revoke execute on function public.delete_card(uuid, text) from public;

grant execute on function public.list_cards(int, int) to anon, authenticated;
grant execute on function public.get_card(uuid) to anon, authenticated;
grant execute on function public.find_cards_by_author(text) to anon, authenticated;
grant execute on function public.create_card(text, text, text, double precision, double precision, text, text, jsonb) to anon, authenticated;
grant execute on function public.verify_card_password(uuid, text) to anon, authenticated;
grant execute on function public.update_card(uuid, text, text, text, text, jsonb) to anon, authenticated;
grant execute on function public.delete_card(uuid, text) to anon, authenticated;

-- 7) 스티커 사진 창고 (이미지만, 1파일 1MB까지) -------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('card-stickers', 'card-stickers', true, 1048576,
        array['image/png', 'image/jpeg', 'image/webp', 'image/gif'])
on conflict (id) do nothing;

-- 올리기만 허용. 고치기·지우기는 브라우저에서 못 한다.
drop policy if exists "card_stickers_upload" on storage.objects;
create policy "card_stickers_upload" on storage.objects
  for insert to anon, authenticated
  with check (bucket_id = 'card-stickers');

-- ============================================================
-- 끝. 아래는 "잘 됐나" 확인용 (실행 결과가 보이면 정상)
-- ============================================================
select 'cards 보관함 잠김(RLS)' as 확인, relrowsecurity as 결과
  from pg_class where oid = 'public.cards'::regclass;
select 'card-stickers 창고' as 확인, (count(*) = 1) as 결과
  from storage.buckets where id = 'card-stickers';
