-- ============================================================
-- 크리스마스 메시지 트리 — 실시간 알림벨 (02)
-- 메시지가 달리거나/고쳐지거나/지워지면 "바뀜(id, 종류)" 신호만 방송한다.
-- 내용·비밀번호는 신호에 싣지 않는다. 화면은 신호를 받으면 서버에서 직접 다시 읽는다.
-- 01_setup.sql 을 먼저 실행한 뒤, SQL Editor에서 이 파일 전체를 한 번 실행한다.
-- ============================================================

create or replace function public._notify_card_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
  v_op text;
begin
  if tg_op = 'DELETE' then
    v_id := old.id;
  else
    v_id := new.id;
  end if;
  v_op := lower(tg_op);

  -- 방송이 실패해도 메시지 저장·삭제는 절대 막지 않는다
  begin
    perform realtime.send(
      jsonb_build_object('op', v_op, 'id', v_id),
      'card_changed',
      'christmas-cards',
      false            -- 공개 채널 (내용이 없는 신호만 흐른다)
    );
  exception when others then
    null;
  end;

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

revoke execute on function public._notify_card_change() from public;

drop trigger if exists trg_cards_notify_ins on public.cards;
create trigger trg_cards_notify_ins
  after insert on public.cards
  for each row execute function public._notify_card_change();

-- 비밀번호 틀린 횟수만 바뀌는 경우에는 울리지 않는다 (내용·모양이 바뀔 때만)
drop trigger if exists trg_cards_notify_upd on public.cards;
create trigger trg_cards_notify_upd
  after update on public.cards
  for each row
  when (old.card_data is distinct from new.card_data
        or old.ornament_type is distinct from new.ornament_type
        or old.card_type is distinct from new.card_type
        or old.url is distinct from new.url)
  execute function public._notify_card_change();

drop trigger if exists trg_cards_notify_del on public.cards;
create trigger trg_cards_notify_del
  after delete on public.cards
  for each row execute function public._notify_card_change();

-- 확인용 (결과에 3줄이 나오면 성공)
select tgname as "알림벨" from pg_trigger
 where tgrelid = 'public.cards'::regclass and tgname like 'trg_cards_notify_%'
 order by tgname;
