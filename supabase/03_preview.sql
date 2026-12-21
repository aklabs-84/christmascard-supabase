-- ============================================================
-- 크리스마스 메시지 트리 — 목록에 메시지 앞부분(미리보기) 추가 (03)
-- list_cards 가 메시지 앞 40글자를 함께 돌려준다 (전체 내용은 여전히 카드를 열 때만)
-- 02까지 실행한 뒤 SQL Editor에서 이 파일 전체를 한 번 실행한다.
-- ============================================================

begin;

drop function if exists public.list_cards(int, int);

create function public.list_cards(p_limit int default 10, p_offset int default 0)
returns table (
  id uuid, author_name text, ornament_type text,
  position_x double precision, position_y double precision,
  card_type text, url text, created_at timestamptz, total bigint,
  preview text
)
language sql
stable
security definer
set search_path = ''
as $$
  select c.id, c.author_name, c.ornament_type, c.position_x, c.position_y,
         c.card_type, c.url, c.created_at, count(*) over () as total,
         left(coalesce(c.card_data->>'message', ''), 40) as preview
    from public.cards c
   order by c.created_at desc
   limit least(greatest(coalesce(p_limit, 10), 1), 50)
  offset greatest(coalesce(p_offset, 0), 0);
$$;

revoke execute on function public.list_cards(int, int) from public;
grant execute on function public.list_cards(int, int) to anon, authenticated;

commit;

-- 확인용 (preview 칸이 보이면 성공)
select author_name as "이름", preview as "미리보기" from public.list_cards(5, 0);
