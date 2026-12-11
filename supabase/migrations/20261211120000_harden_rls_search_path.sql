-- beadyo DB 보안·성능 정리 (2026-12-11, Supabase에 harden_rls_search_path 이름으로 적용함).
-- 데이터 행은 바꾸지 않고 함수 설정과 RLS 정책만 정리한다.

-- 1) SECURITY DEFINER 함수의 search_path를 비워 이름 가로채기 여지를 없앤다. 본문은 이미 스키마를 붙여 쓴다.
alter function public.is_beadyo_editor() set search_path = '';
alter function public.is_beadyo_editor() stable;
alter function public.guard_development_request_update() set search_path = '';
alter function public.guard_development_request_comment_update() set search_path = '';

-- 2) schedules: 똑같은 공개 읽기 정책 2개 중 1개("Public can read schedules"는 남김)를 지운다.
drop policy if exists "read_schedules" on public.schedules;

-- 3) schedules 편집자 정책: 줄마다 다시 계산하던 오너·편집자 비교를 is_beadyo_editor() 1회 호출로 바꾼다.
alter policy "Editors can insert schedules" on public.schedules
  with check ((select public.is_beadyo_editor()));
alter policy "Editors can update schedules" on public.schedules
  using ((select public.is_beadyo_editor())) with check ((select public.is_beadyo_editor()));
alter policy "Editors can delete schedules" on public.schedules
  using ((select public.is_beadyo_editor()));

-- 4) 개발요청·댓글: auth.uid()를 (select auth.uid())로 감싸 쿼리당 1회만 계산한다.
alter policy "본인 요청 등록" on public.development_requests
  with check ((requester_id = (select auth.uid())) and (status = 'received'));
alter policy "본인 요청 수정" on public.development_requests
  using (requester_id = (select auth.uid())) with check (requester_id = (select auth.uid()));
alter policy "본인 요청 삭제" on public.development_requests
  using (requester_id = (select auth.uid()));
alter policy "본인 댓글 등록" on public.development_request_comments
  with check (author_id = (select auth.uid()));
alter policy "본인 댓글 수정" on public.development_request_comments
  using (author_id = (select auth.uid())) with check (author_id = (select auth.uid()));
alter policy "본인 댓글 삭제" on public.development_request_comments
  using (author_id = (select auth.uid()));
