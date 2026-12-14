-- ================================================================
-- Tadren v3.4.5 — Milestone 10.5 Migration (DEV First, Idempotent)
-- Target: DEV Supabase (qjwuajdcyrdlnjplvtsr) ONLY until PROD promotion gate.
-- Adds user-scoped `public.driving_licences` + index + strict `(SELECT auth.uid())` RLS
-- and updates DEV `app_config` -> 3.4.5+34.
-- Zero breaking changes to v2.17.x PROD tables or triggers.
-- ================================================================

CREATE TABLE IF NOT EXISTS public.driving_licences (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    licence_no TEXT NOT NULL,
    remark TEXT,
    valid_from DATE NOT NULL,
    valid_to DATE NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT driving_licences_licence_no_not_blank CHECK (char_length(btrim(licence_no)) > 0),
    CONSTRAINT driving_licences_date_order_check CHECK (valid_to >= valid_from)
);

CREATE INDEX IF NOT EXISTS idx_driving_licences_user_valid_to
    ON public.driving_licences(user_id, valid_to DESC);

ALTER TABLE public.driving_licences ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.driving_licences FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.driving_licences TO authenticated;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'driving_licences'
          AND policyname = 'driving_licences_select_own'
    ) THEN
        CREATE POLICY driving_licences_select_own ON public.driving_licences
            FOR SELECT TO authenticated
            USING ((SELECT auth.uid()) = user_id);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'driving_licences'
          AND policyname = 'driving_licences_insert_own'
    ) THEN
        CREATE POLICY driving_licences_insert_own ON public.driving_licences
            FOR INSERT TO authenticated
            WITH CHECK ((SELECT auth.uid()) = user_id);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'driving_licences'
          AND policyname = 'driving_licences_update_own'
    ) THEN
        CREATE POLICY driving_licences_update_own ON public.driving_licences
            FOR UPDATE TO authenticated
            USING ((SELECT auth.uid()) = user_id)
            WITH CHECK ((SELECT auth.uid()) = user_id);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'driving_licences'
          AND policyname = 'driving_licences_delete_own'
    ) THEN
        CREATE POLICY driving_licences_delete_own ON public.driving_licences
            FOR DELETE TO authenticated
            USING ((SELECT auth.uid()) = user_id);
    END IF;
END $$;

DO $$
BEGIN
    IF to_regclass('public.app_config') IS NOT NULL THEN
        UPDATE public.app_config
           SET latest_version = '3.4.5',
               latest_build = 34,
               min_supported_build = 26,
               is_critical = false,
               update_title = 'Tadren 3.4.5 Available',
               update_notes = 'Floating capsule bottom navigation, Driving Licence tracker with 30-day alerts, persistent retired fuel/service types, Swiss Light contrast & two-column date fixes, and Firebase diagnostics.',
               updated_at = now()
         WHERE platform = 'android';
    END IF;
END $$;
