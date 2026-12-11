CREATE TABLE IF NOT EXISTS broadcast_infos (
    id         UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    date       DATE NOT NULL UNIQUE,
    start_time TIME,
    end_time   TIME,
    vod_urls   TEXT,
    vod_titles TEXT,
    memo       TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE broadcast_infos
ADD COLUMN IF NOT EXISTS vod_titles TEXT;

CREATE OR REPLACE FUNCTION public.is_beadyo_editor()
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    -- 운영자 이메일은 공개 저장소에 원문으로 두지 않고 SHA-256 값으로 비교한다(beadyo-common.js와 같은 값).
    encode(sha256(convert_to(lower(coalesce(auth.jwt() ->> 'email', '')), 'UTF8')), 'hex') = '9be6e351d1e34dcbfa230786a534ce3375461bbebaae4edb67f0a2e82a52583e'
    OR EXISTS (
      SELECT 1
      FROM public.editors e
      WHERE lower(e.email) = lower(coalesce(auth.jwt() ->> 'email', ''))
    );
$$;

ALTER TABLE broadcast_infos ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "read_broadcast_infos" ON broadcast_infos;
DROP POLICY IF EXISTS "write_broadcast_infos" ON broadcast_infos;
DROP POLICY IF EXISTS "editor_write_broadcast_infos" ON broadcast_infos;

CREATE POLICY "read_broadcast_infos"
ON broadcast_infos
FOR SELECT
USING (true);

CREATE POLICY "editor_write_broadcast_infos"
ON broadcast_infos
FOR ALL
TO authenticated
USING (public.is_beadyo_editor())
WITH CHECK (public.is_beadyo_editor());

-- Explicit Data API access; the editor policy continues to protect all writes.
GRANT SELECT ON public.broadcast_infos TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON public.broadcast_infos TO authenticated;

ALTER TABLE schedules
ADD COLUMN IF NOT EXISTS sort_order INTEGER;
