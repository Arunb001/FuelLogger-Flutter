-- ================================================================
-- Tadren v3.4.2 — Milestone 10.2 Migration (DEV First, Idempotent)
-- Target: DEV Supabase (qjwuajdcyrdlnjplvtsr) ONLY until PROD promotion gate.
-- Zero breaking schema/column/table/RPC changes (preserves v2.17.x PROD clients).
-- ================================================================

DO $$
BEGIN
    IF to_regclass('public.app_config') IS NOT NULL THEN
        UPDATE public.app_config
           SET latest_version = '3.4.2',
               latest_build = 31,
               min_supported_build = 26,
               is_critical = false,
               update_title = 'Tadren 3.4.2 Available',
               update_notes = 'Active vehicle color binding on Home pill & mileage curve, custom hex vehicle & fuel grade color pickers, uniform Home telemetry cards, matching Recent Fuel Log card, and even Settings row spacing.',
               updated_at = now()
         WHERE platform = 'android';
    END IF;
END $$;
