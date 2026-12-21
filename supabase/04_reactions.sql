-- ============================================================
-- 크리스마스 메시지 트리 — 반응 ❤️ ⭐ ❄️ (04)
-- 1) cards 에 reactions 칸(하트·별·눈송이 숫자)을 추가한다
-- 2) react_card(id, 종류) : 숫자만 1 올린다 (비밀번호·내용은 건드리지 않는다)
-- 3) get_card 가 reactions 를 함께 돌려준다 (큰 화면을 열 때만 읽는다)
-- 4) 반응은 실시간 알림벨을 울리지 않는다 (02의 알림은 내용이 바뀔 때만 울리도록 이미 되어 있다)
-- 03까지 실행한 뒤 SQL Editor에서 이 파일 전체를 한 번 실행한다.
-- ============================================================

begin;

alter table public.cards
  add column if not exists reactions jsonb not null
  default '{"heart":0,"star":0,"snow":0}'::jsonb;

-- 반응 누르기: 종류는 heart / star / snow 만, 한 메시지당 종류별 최대 9999
create or replace function public.react_card(p_id uuid, p_kind text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_new jsonb;
begin
  if p_kind not in ('heart', 'star', 'snow') then
    return null;
  end if;

  update public.cards c
     set reactions = jsonb_set(
           coalesce(c.reactions, '{"heart":0,"star":0,"snow":0}'::jsonb),
           array[p_kind],
           to_jsonb(least(coalesce((c.reactions->>p_kind)::int, 0) + 1, 9999))
         )
   where c.id = p_id
  returning c.reactions into v_new;

  return v_new;   -- 없는 메시지면 null
end;
$$;

revoke execute on function public.react_card(uuid, text) from public;
grant execute on function public.react_card(uuid, text) to anon, authenticated;

-- get_card 에 reactions 칸 추가 (반환 모양이 바뀌므로 지우고 다시 만든다)
drop function if exists public.get_card(uuid);

create function public.get_card(p_id uuid)
returns table (
  id uuid, author_name text, ornament_type text,
  position_x double precision, position_y double precision,
  card_type text, url text, card_data jsonb,
  created_at timestamptz, updated_at timestamptz,
  reactions jsonb
)
language sql
stable
security definer
set search_path = ''
as $$
  select c.id, c.author_name, c.ornament_type, c.position_x, c.position_y,
         c.card_type, c.url, c.card_data, c.created_at, c.updated_at,
         c.reactions
    from public.cards c
   where c.id = p_id;
$$;

revoke execute on function public.get_card(uuid) from public;
grant execute on function public.get_card(uuid) to anon, authenticated;

commit;

-- 확인용 (reactions 칸에 {"heart":0,...} 가 보이면 성공)
select author_name as "이름", reactions as "반응" from public.cards limit 3;
