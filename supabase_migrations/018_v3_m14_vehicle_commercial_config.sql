-- =============================================================================
-- Migration 018: Tadren Milestone 14 — Vehicle Commercial Flag & App Config 3.6.0+39
-- =============================================================================
-- Safe, idempotent migration. Apply to DEV (qjwuajdcyrdlnjplvtsr) first.
-- =============================================================================

ALTER TABLE public.vehicles
    ADD COLUMN IF NOT EXISTS is_commercial BOOLEAN NOT NULL DEFAULT false;

-- Backfill existing vehicles that already have commercial Road Tax dates or Permits
UPDATE public.vehicles v
SET is_commercial = true
WHERE v.is_commercial = false
  AND (
      v.road_tax_valid_from IS NOT NULL
      OR v.road_tax_valid_to IS NOT NULL
      OR EXISTS (
          SELECT 1
          FROM public.vehicle_permits vp
          WHERE vp.vehicle_id = v.id
      )
  );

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
            '3.6.0',
            39,
            24,
            false,
            'Tadren 3.6.0 Available',
            'Simpler cockpit UI, Vehicles & Garage manager, personal vs commercial gating, History timeline, and streamlined Insights.',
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
