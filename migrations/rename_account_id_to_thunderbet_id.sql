-- Rename the legacy account identifier column for the THUNDERBET rebrand.
-- Run this migration once against the production Supabase database.

DO $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'users'
      AND column_name = 'betnexa_id'
  ) AND NOT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'users'
      AND column_name = 'thunderbet_id'
  ) THEN
    ALTER TABLE public.users RENAME COLUMN betnexa_id TO thunderbet_id;
  ELSIF EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'users'
      AND column_name = 'betnexa_id'
  ) AND EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'users'
      AND column_name = 'thunderbet_id'
  ) THEN
    UPDATE public.users
    SET thunderbet_id = COALESCE(thunderbet_id, betnexa_id)
    WHERE thunderbet_id IS NULL
      AND betnexa_id IS NOT NULL;
    ALTER TABLE public.users DROP COLUMN betnexa_id;
  END IF;
END $$;

ALTER TABLE public.users
  ADD COLUMN IF NOT EXISTS thunderbet_id TEXT;

CREATE UNIQUE INDEX IF NOT EXISTS idx_users_thunderbet_id
  ON public.users (UPPER(thunderbet_id))
  WHERE thunderbet_id IS NOT NULL;

DROP INDEX IF EXISTS public.idx_users_betnexa_id;
