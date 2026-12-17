-- =============================================================================
-- Migration 019: Tadren Milestone 15 — Private Avatars Bucket & App Config 3.6.1+40
-- =============================================================================
-- Safe, idempotent migration. Apply to DEV (qjwuajdcyrdlnjplvtsr) first.
-- =============================================================================

-- L-01: Make avatars bucket private & restrict reads to the owning user
UPDATE storage.buckets
SET public = false
WHERE id = 'avatars';

DROP POLICY IF EXISTS "avatars_public_read" ON storage.objects;
DROP POLICY IF EXISTS "avatars_owner_read" ON storage.objects;

CREATE POLICY "avatars_owner_read"
ON storage.objects
FOR SELECT
TO authenticated
USING (
    bucket_id = 'avatars'
    AND name = (SELECT auth.uid())::text || '.jpg'
);

-- Update app_config to 3.6.1 (Build 40)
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
            '3.6.1',
            40,
            24,
            false,
            'Tadren 3.6.1 Available',
            'Modern sheet pickers, 25-day fill nudge, pill-unified log entry, all-time Fuel Spend tile, and encrypted local storage.',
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
