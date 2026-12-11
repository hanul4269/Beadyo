-- =====================================================
-- 춤영상 검토 상태 공용 저장 테이블
-- Supabase Dashboard -> SQL Editor에서 실행하세요
-- =====================================================

create table if not exists public.dance_video_statuses (
  video_id   text primary key,
  status     text not null default 'review' check (status in ('review', 'approved', 'hidden')),
  title      text,
  source     text,
  song       text,
  url        text,
  thumbnail  text,
  updated_at timestamptz not null default now()
);

create or replace function public.is_beadyo_editor()
returns boolean
language sql
security definer
set search_path = public
as $$
  select
    -- 운영자 이메일은 공개 저장소에 원문으로 두지 않고 SHA-256 값으로 비교한다(beadyo-common.js와 같은 값).
    encode(sha256(convert_to(lower(coalesce(auth.jwt() ->> 'email', '')), 'UTF8')), 'hex') = '9be6e351d1e34dcbfa230786a534ce3375461bbebaae4edb67f0a2e82a52583e'
    or exists (
      select 1
      from public.editors e
      where lower(e.email) = lower(coalesce(auth.jwt() ->> 'email', ''))
    );
$$;

alter table public.dance_video_statuses enable row level security;

drop policy if exists "dance_video_statuses public read" on public.dance_video_statuses;
drop policy if exists "dance_video_statuses editor insert" on public.dance_video_statuses;
drop policy if exists "dance_video_statuses editor update" on public.dance_video_statuses;
drop policy if exists "dance_video_statuses editor delete" on public.dance_video_statuses;

create policy "dance_video_statuses public read" on public.dance_video_statuses
  for select using (true);

create policy "dance_video_statuses editor insert" on public.dance_video_statuses
  for insert to authenticated with check (public.is_beadyo_editor());

create policy "dance_video_statuses editor update" on public.dance_video_statuses
  for update to authenticated using (public.is_beadyo_editor()) with check (public.is_beadyo_editor());

create policy "dance_video_statuses editor delete" on public.dance_video_statuses
  for delete to authenticated using (public.is_beadyo_editor());

-- Data API privileges are separate from the editor-only RLS policies above.
grant select on public.dance_video_statuses to anon, authenticated;
grant insert, update, delete on public.dance_video_statuses to authenticated;
