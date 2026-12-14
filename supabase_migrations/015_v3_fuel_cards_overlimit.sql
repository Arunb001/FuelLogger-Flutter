-- ================================================================
-- Tadren v3.5.1 — Milestone 12 Migration (Idempotent)
-- Target: DEV Supabase first, then PROD promotion after verification.
-- Adds:
--   1. public.fuel_cards.allow_overlimit (BOOLEAN NOT NULL DEFAULT false)
--   2. Upsert public.app_config -> 3.5.1+36 (min_supported_build = 24)
-- Zero breaking changes to existing v2.17.x PROD clients.
-- ================================================================

GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;

-- ── 1. Fuel Cards Over-Limit Toggle (UX-12.2) ──

ALTER TABLE public.fuel_cards
    ADD COLUMN IF NOT EXISTS allow_overlimit BOOLEAN NOT NULL DEFAULT false;

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.fuel_cards TO authenticated;

-- ── 2. Remote App Config Version Metadata (3.5.1 Build 36) ──

DO $$
BEGIN
    IF to_regclass('public.app_config') IS NOT NULL THEN
        INSERT INTO public.app_config (
            platform,
            latest_version,
            latest_build,
            min_supported_build,
            is_critical,
            update_title,
            update_notes,
            play_store_url,
            updated_at
        )
        VALUES (
            'android',
            '3.5.1',
            36,
            24,
            false,
            'Tadren 3.5.1 Available',
            'Fuel Card Over-Limit balance tracking, multi-category Fuel, Service & Trips PDF/CSV reports, lowest-days Insurance expiry alerts, and commercial permit refinements.',
            'https://play.google.com/store/apps/details?id=com.fuellogger.app',
            now()
        )
        ON CONFLICT (platform) DO UPDATE
        SET latest_version = EXCLUDED.latest_version,
            latest_build = EXCLUDED.latest_build,
            min_supported_build = EXCLUDED.min_supported_build,
            is_critical = EXCLUDED.is_critical,
            update_title = EXCLUDED.update_title,
            update_notes = EXCLUDED.update_notes,
            play_store_url = EXCLUDED.play_store_url,
            updated_at = now();
    END IF;
END $$;
