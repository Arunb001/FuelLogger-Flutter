-- ================================================================
-- Tadren v3.4.0 — Milestone 9 & 10 Migration (DEV First, Idempotent)
-- Target: DEV Supabase (qjwuajdcyrdlnjplvtsr) ONLY until PROD promotion gate.
-- Zero breaking schema/column/table/RPC changes (preserves v2.17.x PROD clients).
-- ================================================================

DO $$
BEGIN
    IF to_regclass('public.app_config') IS NOT NULL THEN
        UPDATE public.app_config
           SET latest_version = '3.4.0',
               latest_build = 29,
               min_supported_build = 26,
               is_critical = false,
               update_title = 'Tadren 3.4 Available',
               update_notes = 'Tadren rebrand with Precision Telemetry Cockpit & Swiss Light theme, 5-second one-handed fill-up sheet, vertical log timeline, and Glovebox Bay utilities.',
               updated_at = now()
         WHERE platform = 'android';
    END IF;
END $$;
