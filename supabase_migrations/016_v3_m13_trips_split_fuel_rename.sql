-- ================================================================
-- Tadren v3.5.2 — Milestone 13 Migration (DEV First, Idempotent)
-- Target: DEV Supabase (qjwuajdcyrdlnjplvtsr) ONLY until PROD promotion gate.
-- Zero DROP or DELETE statements; safe to re-run multiple times.
-- Adds / Updates:
--   1. Canonical fuel type rename: 'Standard petrol' -> 'Standard / Unleaded'
--      in public.fuel_types (collision-safe), public.fuel_logs, & handle_new_user()
--   2. public.trips equal-split columns + CHECK constraints (FEAT-13.2)
--   3. public.trip_items.is_split BOOLEAN NOT NULL DEFAULT false (FEAT-13.2)
--   4. DEV public.app_config -> 3.5.2+37 (min_supported_build = 24, is_critical = false)
-- ================================================================

GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;

-- ── 1. Canonical Default Fuel Rename ('Standard petrol' -> 'Standard / Unleaded') ──

DO $$
BEGIN
    IF to_regclass('public.fuel_types') IS NOT NULL THEN
        WITH ranked_standard AS (
            SELECT ft.id,
                   ft.user_id,
                   ROW_NUMBER() OVER (
                       PARTITION BY ft.user_id
                       ORDER BY ft.created_at ASC NULLS LAST, ft.id ASC
                   ) AS rn
            FROM public.fuel_types ft
            WHERE lower(btrim(ft.name)) = 'standard petrol'
        )
        UPDATE public.fuel_types ft
           SET name = 'Standard / Unleaded'
          FROM ranked_standard rs
         WHERE ft.id = rs.id
           AND rs.rn = 1
           AND NOT EXISTS (
               SELECT 1
               FROM public.fuel_types ft2
               WHERE ft2.user_id = ft.user_id
                 AND lower(btrim(ft2.name)) = 'standard / unleaded'
           );
    END IF;

    IF to_regclass('public.fuel_logs') IS NOT NULL THEN
        UPDATE public.fuel_logs
           SET fuel_type = 'Standard / Unleaded'
         WHERE lower(btrim(fuel_type)) = 'standard petrol';
    END IF;
END $$;

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    INSERT INTO public.vehicles (user_id, name, is_active)
    VALUES (NEW.id, 'My Vehicle', true);

    INSERT INTO public.fuel_types (user_id, name, color)
    VALUES (NEW.id, 'Standard / Unleaded', '#FF5252')
    ON CONFLICT DO NOTHING;

    IF to_regclass('public.service_types') IS NOT NULL THEN
        INSERT INTO public.service_types (user_id, name)
        VALUES (NEW.id, 'General Repair')
        ON CONFLICT DO NOTHING;
    END IF;

    RETURN NEW;
END;
$$;

-- ── 2. Trips Equal-Split Columns & Constraints (FEAT-13.2) ──

ALTER TABLE public.trips
    ADD COLUMN IF NOT EXISTS split_mode TEXT NOT NULL DEFAULT 'none',
    ADD COLUMN IF NOT EXISTS split_count INT NOT NULL DEFAULT 2,
    ADD COLUMN IF NOT EXISTS split_include_fuel BOOLEAN NOT NULL DEFAULT true,
    ADD COLUMN IF NOT EXISTS split_include_service BOOLEAN NOT NULL DEFAULT true;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'trips_split_mode_check'
          AND conrelid = 'public.trips'::regclass
    ) THEN
        ALTER TABLE public.trips
            ADD CONSTRAINT trips_split_mode_check
            CHECK (split_mode IN ('none', 'whole', 'selected'));
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'trips_split_count_check'
          AND conrelid = 'public.trips'::regclass
    ) THEN
        ALTER TABLE public.trips
            ADD CONSTRAINT trips_split_count_check
            CHECK (split_count >= 2 AND split_count <= 99);
    END IF;
END $$;

-- ── 3. Trip Items Split Selection Flag (FEAT-13.2) ──

ALTER TABLE public.trip_items
    ADD COLUMN IF NOT EXISTS is_split BOOLEAN NOT NULL DEFAULT false;

-- ── 4. Remote DEV App Config Version Metadata (3.5.2 Build 37) ──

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
            '3.5.2',
            37,
            24,
            false,
            'Tadren 3.5.2 Available',
            'Equal Trip Cost Split, Dark & OLED Black Mode, fuel type renaming, and streamlined cockpit clarity.',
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
