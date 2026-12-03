-- ================================================================
-- Tadren v3.4.1 — Milestone 10.1 Migration (DEV First, Idempotent)
-- Target: DEV Supabase (qjwuajdcyrdlnjplvtsr) ONLY until PROD promotion gate.
-- Zero breaking schema/column/table/RPC changes (preserves v2.17.x PROD clients).
-- ================================================================

DO $$
BEGIN
    IF to_regclass('public.app_config') IS NOT NULL THEN
        UPDATE public.app_config
           SET latest_version = '3.4.1',
               latest_build = 30,
               min_supported_build = 26,
               is_critical = false,
               update_title = 'Tadren 3.4.1 Available',
               update_notes = 'Cockpit Dark & Swiss Light UI parity polish across Home, one-handed Fill-Up sheet, Timeline, Insights, Glovebox Bay utilities, and Settings.',
               updated_at = now()
         WHERE platform = 'android';
    END IF;
END $$;
