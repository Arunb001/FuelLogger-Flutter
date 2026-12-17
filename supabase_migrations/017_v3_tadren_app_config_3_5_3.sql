-- =============================================================================
-- Migration 017: Tadren Milestone 13.1 — App Config v3.5.3 (Build 38)
-- =============================================================================
-- Safe, idempotent migration. Apply to DEV (qjwuajdcyrdlnjplvtsr) first.
-- =============================================================================

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM information_schema.tables
        WHERE table_schema = 'public'
          AND table_name = 'app_config'
    ) THEN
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
            '3.5.3',
            38,
            24,
            false,
            'Tadren 3.5.3 Available',
            'High-contrast Fuel Card switches, cleaner Trip Split controls, and 1.3x layout polish.',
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
