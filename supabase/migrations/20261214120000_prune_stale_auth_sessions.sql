-- 30일 동안 쓰지 않은 로그인 유지 정보(auth.sessions)를 매일 자동으로 지운다.
--
-- 왜: 로그인 유지 정보에는 로그인할 때의 IP 주소와 브라우저 정보가 들어 있고,
--     만료가 없어 로그아웃하지 않은 기기의 기록이 몇 달씩 남았다(2026-12-14 확인:
--     26건 중 16건이 30일 넘게 안 쓰임). 개인정보 처리방침 3번에 이 기준을 적었다.
-- 범위: 마지막 사용 시각(refreshed_at, 없으면 updated_at, created_at)이 30일보다 오래된 행만.
--       딸린 auth.refresh_tokens 등은 외래 키 CASCADE로 함께 지워진다.
--       편집자 계정(auth.users)은 건드리지 않는다. 지워진 기기는 다시 로그인하면 된다.
-- 시각: 매일 04:45 KST = 19:45 UTC (실행 기록 정리 04:30 KST 다음)

select cron.schedule('beadyo-stale-session-cleanup', '45 19 * * *',
  $$delete from auth.sessions where coalesce(refreshed_at, updated_at, created_at) < now() - interval '30 days'$$);

-- =====================================================
-- 되돌리기 (필요할 때 SQL Editor에서 실행)
--
-- select cron.unschedule('beadyo-stale-session-cleanup');
--
-- 지운 로그인 유지 정보는 되살릴 수 없다. 해당 기기에서 다시 로그인하면 새로 생긴다.
