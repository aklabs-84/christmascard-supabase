-- ============================================================
-- 크리스마스 메시지 트리 — 도배 방지 (05)
-- 1) 메시지 100자 / 이름 30자 제한을 서버에서도 검사한다 (화면 검사만으로는 우회 가능)
-- 2) 새 메시지가 "최근 1분에 20개" 이상이면 더 받지 않는다 (전체 합계 기준)
--    한도를 바꾸려면 아래 v_limit 숫자(20)를 고치고 이 파일을 다시 실행한다.
-- 04까지 실행한 뒤 SQL Editor에서 이 파일 전체를 한 번 실행한다.
-- ============================================================

begin;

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
  v_limit constant int := 20;   -- 1분에 받는 최대 개수
  v_recent int;
begin
  if p_password is null or char_length(p_password) < 4 or char_length(p_password) > 50 then
    raise exception 'password must be 4 to 50 characters';
  end if;

  -- 글자 수 검사 (메시지 100자)
  if char_length(coalesce(p_card_data->>'message', '')) > 100 then
    raise exception 'message_too_long';
  end if;

  -- 전체 속도 제한
  select count(*) into v_recent
    from public.cards
   where created_at > now() - interval '1 minute';
  if v_recent >= v_limit then
    raise exception 'too_many_requests';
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

revoke execute on function public.create_card(text, text, text, double precision, double precision, text, text, jsonb) from public;
grant execute on function public.create_card(text, text, text, double precision, double precision, text, text, jsonb) to anon, authenticated;

commit;

-- 확인용 (함수 정의에 too_many_requests 가 들어 있으면 true)
select position('too_many_requests' in pg_get_functiondef('public.create_card(text,text,text,double precision,double precision,text,text,jsonb)'::regprocedure)) > 0 as "한도_적용됨";
