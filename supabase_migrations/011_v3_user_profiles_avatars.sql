-- ================================================================
-- Tadren v3.4.3 — Milestone 10.3 Migration (DEV First, Idempotent)
-- Target: DEV Supabase (qjwuajdcyrdlnjplvtsr) ONLY until PROD promotion gate.
-- Adds lightweight `public.user_profiles` (~100B/user) + `avatars` Storage bucket
-- (`avatars/{userId}.jpg` overwritten <= 256px) and updates DEV `app_config` -> 3.4.3+32.
-- Zero breaking changes to v2.17.x PROD tables or triggers.
-- ================================================================

CREATE TABLE IF NOT EXISTS public.user_profiles (
    user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    custom_name TEXT,
    custom_avatar_url TEXT,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.user_profiles ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.user_profiles FROM PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.user_profiles TO authenticated;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'user_profiles'
          AND policyname = 'user_profiles_select_own'
    ) THEN
        CREATE POLICY user_profiles_select_own ON public.user_profiles
            FOR SELECT TO authenticated
            USING ((SELECT auth.uid()) = user_id);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'user_profiles'
          AND policyname = 'user_profiles_insert_own'
    ) THEN
        CREATE POLICY user_profiles_insert_own ON public.user_profiles
            FOR INSERT TO authenticated
            WITH CHECK ((SELECT auth.uid()) = user_id);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'user_profiles'
          AND policyname = 'user_profiles_update_own'
    ) THEN
        CREATE POLICY user_profiles_update_own ON public.user_profiles
            FOR UPDATE TO authenticated
            USING ((SELECT auth.uid()) = user_id)
            WITH CHECK ((SELECT auth.uid()) = user_id);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'user_profiles'
          AND policyname = 'user_profiles_delete_own'
    ) THEN
        CREATE POLICY user_profiles_delete_own ON public.user_profiles
            FOR DELETE TO authenticated
            USING ((SELECT auth.uid()) = user_id);
    END IF;
END $$;

-- Dedicated `avatars` Storage bucket (`<= 512 KB`, jpeg/png, single-file-per-user overwrite).
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'avatars',
    'avatars',
    true,
    524288,
    ARRAY['image/jpeg', 'image/png']
)
ON CONFLICT (id) DO UPDATE
   SET public = EXCLUDED.public,
       file_size_limit = EXCLUDED.file_size_limit,
       allowed_mime_types = EXCLUDED.allowed_mime_types;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'storage'
          AND tablename = 'objects'
          AND policyname = 'avatars_public_read'
    ) THEN
        CREATE POLICY avatars_public_read ON storage.objects
            FOR SELECT
            USING (bucket_id = 'avatars');
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'storage'
          AND tablename = 'objects'
          AND policyname = 'avatars_owner_insert'
    ) THEN
        CREATE POLICY avatars_owner_insert ON storage.objects
            FOR INSERT TO authenticated
            WITH CHECK (
                bucket_id = 'avatars'
                AND name = ((SELECT auth.uid())::text || '.jpg')
            );
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'storage'
          AND tablename = 'objects'
          AND policyname = 'avatars_owner_update'
    ) THEN
        CREATE POLICY avatars_owner_update ON storage.objects
            FOR UPDATE TO authenticated
            USING (
                bucket_id = 'avatars'
                AND name = ((SELECT auth.uid())::text || '.jpg')
            )
            WITH CHECK (
                bucket_id = 'avatars'
                AND name = ((SELECT auth.uid())::text || '.jpg')
            );
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'storage'
          AND tablename = 'objects'
          AND policyname = 'avatars_owner_delete'
    ) THEN
        CREATE POLICY avatars_owner_delete ON storage.objects
            FOR DELETE TO authenticated
            USING (
                bucket_id = 'avatars'
                AND name = ((SELECT auth.uid())::text || '.jpg')
            );
    END IF;
END $$;

DO $$
BEGIN
    IF to_regclass('public.app_config') IS NOT NULL THEN
        UPDATE public.app_config
           SET latest_version = '3.4.3',
               latest_build = 32,
               min_supported_build = 26,
               is_critical = false,
               update_title = 'Tadren 3.4.3 Available',
               update_notes = 'Pure OLED Obsidian borderless theme, editable Account Profile & avatar, floating System Keyboard HUD, Marks timeline fixes, and Signal Red Utilities/Reports.',
               updated_at = now()
         WHERE platform = 'android';
    END IF;
END $$;
