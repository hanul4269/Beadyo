-- 새 계정은 ⚙ 편집 설정 → 편집자 관리(public.editors)에 등록된 이메일과 운영자만 만들 수 있게 한다.
-- Supabase Auth의 "Before User Created" 훅으로 연결해서 쓴다(대시보드 Authentication → Auth Hooks).
-- 이미 계정이 있는 사람의 로그인에는 호출되지 않는다. 새 계정을 만들 때만 호출된다.
-- 운영자 이메일은 평문 대신 사이트 코드(beadyo-common.js OWNER_EMAIL_SHA256)와 같은 SHA-256 값으로 비교한다.

create or replace function public.hook_beadyo_signup_allowlist(event jsonb)
returns jsonb
language plpgsql
stable
set search_path = ''
as $$
declare
  v_email text := lower(coalesce(event->'user'->>'email', ''));
begin
  if v_email <> '' and (
       exists (select 1 from public.editors e where lower(e.email) = v_email)
       or encode(sha256(convert_to(v_email, 'UTF8')), 'hex')
          = '9be6e351d1e34dcbfa230786a534ce3375461bbebaae4edb67f0a2e82a52583e'
     ) then
    return '{}'::jsonb;
  end if;

  return jsonb_build_object(
    'error', jsonb_build_object(
      'http_code', 403,
      'message', '편집자로 등록된 계정만 로그인할 수 있습니다.'
    )
  );
end;
$$;

grant execute on function public.hook_beadyo_signup_allowlist(jsonb) to supabase_auth_admin;
revoke execute on function public.hook_beadyo_signup_allowlist(jsonb) from public, anon, authenticated;

-- 훅은 supabase_auth_admin 역할로 실행되므로 편집자 명단을 읽을 권한과 RLS 정책이 필요하다.
grant select on table public.editors to supabase_auth_admin;
create policy "Auth hook reads editors" on public.editors
  for select to supabase_auth_admin using (true);
