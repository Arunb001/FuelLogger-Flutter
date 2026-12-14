-- ================================================================
-- Fuel Logger v3.3.0 — Milestone 8 Migration (DEV First, Idempotent)
-- Features:
--   1. public.service_logs.service_name (optional friendly service name)
--   2. public.vehicles FC columns (fc_valid_from, fc_valid_to, fc_renewal_months)
--   3. public.vehicle_insurances multi-policy table + indexes + RLS + GRANTs
--   4. Updated app_config metadata (3.3.0 Build 28)
-- ================================================================

-- ── 1. Optional Service Name on service_logs (P8.4 / F5) ──

ALTER TABLE public.service_logs
    ADD COLUMN IF NOT EXISTS service_name TEXT;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.service_logs TO authenticated;

-- ── 2. Per-Vehicle Fitness Certificate (FC) Columns (F12) ──

ALTER TABLE public.vehicles
    ADD COLUMN IF NOT EXISTS fc_valid_from DATE,
    ADD COLUMN IF NOT EXISTS fc_valid_to DATE,
    ADD COLUMN IF NOT EXISTS fc_renewal_months INT;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'vehicles_fc_renewal_months_check'
    ) THEN
        ALTER TABLE public.vehicles
            ADD CONSTRAINT vehicles_fc_renewal_months_check
            CHECK (fc_renewal_months IS NULL OR (fc_renewal_months >= 1 AND fc_renewal_months <= 240));
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'vehicles_fc_date_order_check'
    ) THEN
        ALTER TABLE public.vehicles
            ADD CONSTRAINT vehicles_fc_date_order_check
            CHECK (fc_valid_from IS NULL OR fc_valid_to IS NULL OR fc_valid_to >= fc_valid_from);
    END IF;
END $$;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.vehicles TO authenticated;

-- ── 3. Multi-Policy Vehicle Insurance Table (F11) ──

CREATE TABLE IF NOT EXISTS public.vehicle_insurances (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    vehicle_id UUID NOT NULL REFERENCES public.vehicles(id) ON DELETE CASCADE,
    insurance_name TEXT NOT NULL,
    valid_from DATE NOT NULL,
    valid_to DATE NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT vehicle_insurances_date_order_check CHECK (valid_to >= valid_from)
);

CREATE INDEX IF NOT EXISTS idx_vehicle_insurances_vehicle_valid_to
    ON public.vehicle_insurances(vehicle_id, valid_to DESC);

CREATE INDEX IF NOT EXISTS idx_vehicle_insurances_user
    ON public.vehicle_insurances(user_id);

ALTER TABLE public.vehicle_insurances ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "vehicle_insurances_own" ON public.vehicle_insurances;
CREATE POLICY "vehicle_insurances_own"
    ON public.vehicle_insurances FOR ALL
    TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.vehicle_insurances TO authenticated;

-- ── 4. Remote App Config Version Metadata (3.3.0 Build 28) ──

DO $$
BEGIN
    IF to_regclass('public.app_config') IS NOT NULL THEN
        UPDATE public.app_config
           SET latest_version = '3.3.0',
               latest_build = 28,
               min_supported_build = 26,
               is_critical = false,
               update_title = 'Fuel Logger 3.3 Available',
               update_notes = 'Vehicle Insurance & FC trackers, Reports (CSV & PDF), AppBar vehicle switcher, and UI polish.',
               updated_at = now()
         WHERE platform = 'android';
    END IF;
END $$;
