-- ================================================================
-- Tadren v3.4.4 — Milestone 10.4 Migration (DEV First, Idempotent)
-- Target: DEV Supabase (qjwuajdcyrdlnjplvtsr) ONLY until PROD promotion gate.
-- Bumps DEV `app_config` -> 3.4.4 (Build 33) for R1 Tachometer Pull-to-Refresh.
-- ================================================================

DO $$
BEGIN
    IF to_regclass('public.app_config') IS NOT NULL THEN
        UPDATE public.app_config
           SET latest_version = '3.4.4',
               latest_build = 33,
               min_supported_build = 26,
               is_critical = false,
               update_title = 'Tadren 3.4.4 Available',
               update_notes = 'Custom Signal-Red R1 tachometer pull-to-refresh gauge across all screens.',
               updated_at = now()
         WHERE platform = 'android';
    END IF;
END $$;
