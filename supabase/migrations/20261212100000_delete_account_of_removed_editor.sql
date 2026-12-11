-- 편집자 관리에서 편집자를 빼면 그 사람의 로그인 계정(auth.users)도 바로 지운다.
-- 개인정보 처리방침 3항 "편집자에서 빠지면 지운다"를 운영자가 손으로 하지 않아도 지켜지게 하는 것.
--
-- 계정이 지워져도 개발요청란 글·댓글은 그대로 남긴다(2026-12-12 운영자 결정).
--   예전에는 auth.users로 이어진 외래 키가 ON DELETE CASCADE라 계정을 지우면 글·댓글(그 글의 다른 사람 댓글 포함)이
--   함께 지워졌다. 그 외래 키만 없앤다. 글쓴이 이름·프로필 사진·내용·수정 시각은 바뀌지 않고,
--   requester_id/author_id는 더 이상 어떤 계정과도 이어지지 않는 값으로 남는다.
--   새 글·댓글은 지금처럼 RLS(본인 요청 등록·본인 댓글 등록)가 로그인한 본인 id만 넣게 막는다.
-- 계정과 함께 지워지는 것: 로그인 기록(auth.sessions 등), 알림 등록(push_subscriptions, private.push_owners).
-- 지우지 않는 경우: 운영자 계정, 같은 이메일이 명단에 아직 남아 있는 경우(중복 등록).
-- 계정 삭제가 실패하면 편집자 삭제도 함께 취소되어 화면에 "삭제 실패"가 뜬다.

alter table public.development_requests
  drop constraint if exists development_requests_requester_id_fkey;
alter table public.development_request_comments
  drop constraint if exists development_request_comments_author_id_fkey;

create or replace function private.delete_account_of_removed_editor()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_email text := lower(trim(coalesce(old.email, '')));
begin
  if v_email = '' then
    return old;
  end if;

  -- 운영자 계정은 지우지 않는다(이메일 원문 대신 SHA-256 비교, beadyo-common.js와 같은 값).
  if encode(sha256(convert_to(v_email, 'UTF8')), 'hex')
     = '9be6e351d1e34dcbfa230786a534ce3375461bbebaae4edb67f0a2e82a52583e' then
    return old;
  end if;

  -- 같은 이메일이 명단에 아직 있으면 계정을 남긴다.
  if exists (select 1 from public.editors e where lower(trim(e.email)) = v_email) then
    return old;
  end if;

  delete from auth.users u where lower(u.email) = v_email;
  return old;
end;
$$;

revoke all on function private.delete_account_of_removed_editor() from public, anon, authenticated;

comment on function private.delete_account_of_removed_editor() is
  '편집자 관리에서 편집자를 빼면 그 로그인 계정을 지운다(운영자 계정 제외, 개발요청 글·댓글은 남김).';

drop trigger if exists editors_delete_removed_account on public.editors;
create trigger editors_delete_removed_account
  after delete on public.editors
  for each row execute function private.delete_account_of_removed_editor();
