-- UP 랭킹 수집을 UP 이벤트가 있을 때만 돌린다.
--
-- 왜: 이벤트가 하나도 없어도 10분마다 수집기(Edge Function)를 불러 SOOP까지 확인했다(하루 144번).
-- 어떻게:
--   1) 10분 예약은 그대로 두되, DB 안에서 "켜진 이벤트가 있나?"만 먼저 본다.
--      없으면 수집기를 부르지 않는다. 단, 화면용 순위에 지난 이벤트 순위가 아직 남아 있으면
--      한 번 더 불러 비운다(처리방침 "이벤트가 끝나면 다음 수집 때 비워집니다").
--   2) 이벤트를 등록·삭제하거나 켜기/끄기·주소·이름을 고치는 순간 한 번 바로 수집한다.
--      순서 바꾸기·첫 화면 표시 같은 변경으로는 부르지 않는다.
--      바로 수집이 실패해도 편집자의 등록·수정은 막지 않는다(경고만 남김).
-- 2026-12-14 Supabase 서버에서 SOOP 댓글 API를 일반 요청으로 받아오는 것을 확인한 뒤 적용.

-- 1) 10분 예약: 이벤트가 있거나 남은 순위가 있을 때만
select cron.schedule('beadyo-up-ranking', '2-59/10 * * * *', $$
select private.invoke_collector('up')
where exists (select 1 from public.up_events where is_active)
   or exists (
     select 1 from public.site_runtime_cache
     where cache_key in ('up_ranking', 'up_ranking__edge')
       and case when jsonb_typeof(payload->'events') = 'array'
                then jsonb_array_length(payload->'events') else 0 end > 0)
$$);

-- 2) 등록·수정·삭제 즉시 한 번 수집
create or replace function private.collect_up_ranking_now()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  begin
    perform private.invoke_collector('up');
  exception when others then
    raise warning 'collect_up_ranking_now skipped: %', sqlerrm;
  end;
  return null;
end;
$$;

revoke all on function private.collect_up_ranking_now() from public;

drop trigger if exists up_events_collect_now on public.up_events;
create trigger up_events_collect_now
after insert or delete or update of is_active, soop_url, title, tab_name
on public.up_events
for each statement
execute function private.collect_up_ranking_now();

-- =====================================================
-- 되돌리기 (필요할 때 SQL Editor에서 실행)
--
-- drop trigger if exists up_events_collect_now on public.up_events;
-- drop function if exists private.collect_up_ranking_now();
-- select cron.schedule('beadyo-up-ranking', '2-59/10 * * * *',
--   $$select private.invoke_collector('up')$$);
