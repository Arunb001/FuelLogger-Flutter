-- ================================================================
-- Tadren v3.5.0 — Milestone 11 Migration (DEV First, Idempotent)
-- Target: DEV Supabase (qjwuajdcyrdlnjplvtsr) ONLY until PROD promotion gate.
-- Adds:
--   1. public.vehicles Road Tax columns (road_tax_valid_from, road_tax_valid_to + CHECK)
--   2. public.touch_updated_at() trigger helper
--   3. public.vehicle_permits + indexes + strict RLS + trigger
--   4. public.trips + indexes + strict RLS + trigger
--   5. public.trip_items + FK/order/partial-unique indexes + strict RLS + trigger
--   6. DEV app_config update -> 3.5.0+35 (min_supported_build = 26)
-- Zero breaking changes to v2.17.x PROD tables or triggers.
-- ================================================================

GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;

-- ── 1. Per-Vehicle Commercial Road Tax Columns (FEAT-02) ──

ALTER TABLE public.vehicles
    ADD COLUMN IF NOT EXISTS road_tax_valid_from DATE,
    ADD COLUMN IF NOT EXISTS road_tax_valid_to DATE;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'vehicles_road_tax_date_order_check'
          AND conrelid = 'public.vehicles'::regclass
    ) THEN
        ALTER TABLE public.vehicles
            ADD CONSTRAINT vehicles_road_tax_date_order_check
            CHECK (
                road_tax_valid_from IS NULL
                OR road_tax_valid_to IS NULL
                OR road_tax_valid_to >= road_tax_valid_from
            );
    END IF;
END $$;

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.vehicles TO authenticated;

-- ── 2. Shared BEFORE UPDATE Timestamp Trigger Helper ──

CREATE OR REPLACE FUNCTION public.touch_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    NEW.updated_at := pg_catalog.now();
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.touch_updated_at() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.touch_updated_at() TO authenticated, service_role;

-- ── 3. Vehicle Commercial Permits Table (FEAT-02) ──

CREATE TABLE IF NOT EXISTS public.vehicle_permits (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    vehicle_id UUID NOT NULL REFERENCES public.vehicles(id) ON DELETE CASCADE,
    permit_for TEXT NOT NULL,
    valid_from DATE NOT NULL,
    valid_to DATE NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT vehicle_permits_permit_for_not_blank
        CHECK (char_length(btrim(permit_for)) > 0),
    CONSTRAINT vehicle_permits_date_order_check
        CHECK (valid_to >= valid_from)
);

CREATE INDEX IF NOT EXISTS idx_vehicle_permits_vehicle_valid_to
    ON public.vehicle_permits(vehicle_id, valid_to DESC);

CREATE INDEX IF NOT EXISTS idx_vehicle_permits_user
    ON public.vehicle_permits(user_id);

ALTER TABLE public.vehicle_permits ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.vehicle_permits FROM PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.vehicle_permits TO authenticated;

DROP POLICY IF EXISTS vehicle_permits_select_own ON public.vehicle_permits;
CREATE POLICY vehicle_permits_select_own ON public.vehicle_permits
    FOR SELECT TO authenticated
    USING ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS vehicle_permits_insert_own ON public.vehicle_permits;
CREATE POLICY vehicle_permits_insert_own ON public.vehicle_permits
    FOR INSERT TO authenticated
    WITH CHECK (
        (SELECT auth.uid()) = user_id
        AND EXISTS (
            SELECT 1
            FROM public.vehicles v
            WHERE v.id = vehicle_id
              AND v.user_id = (SELECT auth.uid())
        )
    );

DROP POLICY IF EXISTS vehicle_permits_update_own ON public.vehicle_permits;
CREATE POLICY vehicle_permits_update_own ON public.vehicle_permits
    FOR UPDATE TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK (
        (SELECT auth.uid()) = user_id
        AND EXISTS (
            SELECT 1
            FROM public.vehicles v
            WHERE v.id = vehicle_id
              AND v.user_id = (SELECT auth.uid())
        )
    );

DROP POLICY IF EXISTS vehicle_permits_delete_own ON public.vehicle_permits;
CREATE POLICY vehicle_permits_delete_own ON public.vehicle_permits
    FOR DELETE TO authenticated
    USING ((SELECT auth.uid()) = user_id);

DROP TRIGGER IF EXISTS trg_vehicle_permits_touch_updated_at ON public.vehicle_permits;
CREATE TRIGGER trg_vehicle_permits_touch_updated_at
    BEFORE UPDATE ON public.vehicle_permits
    FOR EACH ROW
    EXECUTE FUNCTION public.touch_updated_at();

-- ── 4. Trips Accounting Header Table (FEAT-03) ──

CREATE TABLE IF NOT EXISTS public.trips (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    vehicle_id UUID NOT NULL REFERENCES public.vehicles(id) ON DELETE CASCADE,
    trip_name TEXT NOT NULL,
    start_location TEXT NOT NULL,
    is_round_trip BOOLEAN NOT NULL DEFAULT false,
    start_odometer NUMERIC(10, 1) NOT NULL,
    end_odometer NUMERIC(10, 1),
    status TEXT NOT NULL DEFAULT 'open',
    used_fuel_cost_override NUMERIC(10, 2),
    computed_used_fuel_cost NUMERIC(10, 2),
    used_fuel_is_estimated BOOLEAN NOT NULL DEFAULT false,
    started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ended_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT trips_trip_name_not_blank
        CHECK (char_length(btrim(trip_name)) > 0),
    CONSTRAINT trips_start_location_not_blank
        CHECK (char_length(btrim(start_location)) > 0),
    CONSTRAINT trips_status_check
        CHECK (status IN ('open', 'closed')),
    CONSTRAINT trips_start_odometer_non_negative
        CHECK (start_odometer >= 0),
    CONSTRAINT trips_odometer_order_check
        CHECK (end_odometer IS NULL OR end_odometer >= start_odometer),
    CONSTRAINT trips_used_fuel_override_non_negative
        CHECK (used_fuel_cost_override IS NULL OR used_fuel_cost_override >= 0),
    CONSTRAINT trips_computed_used_fuel_non_negative
        CHECK (computed_used_fuel_cost IS NULL OR computed_used_fuel_cost >= 0)
);

CREATE INDEX IF NOT EXISTS idx_trips_vehicle_started_at
    ON public.trips(vehicle_id, started_at DESC);

CREATE INDEX IF NOT EXISTS idx_trips_user
    ON public.trips(user_id);

ALTER TABLE public.trips ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.trips FROM PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.trips TO authenticated;

DROP POLICY IF EXISTS trips_select_own ON public.trips;
CREATE POLICY trips_select_own ON public.trips
    FOR SELECT TO authenticated
    USING ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS trips_insert_own ON public.trips;
CREATE POLICY trips_insert_own ON public.trips
    FOR INSERT TO authenticated
    WITH CHECK (
        (SELECT auth.uid()) = user_id
        AND EXISTS (
            SELECT 1
            FROM public.vehicles v
            WHERE v.id = vehicle_id
              AND v.user_id = (SELECT auth.uid())
        )
    );

DROP POLICY IF EXISTS trips_update_own ON public.trips;
CREATE POLICY trips_update_own ON public.trips
    FOR UPDATE TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK (
        (SELECT auth.uid()) = user_id
        AND EXISTS (
            SELECT 1
            FROM public.vehicles v
            WHERE v.id = vehicle_id
              AND v.user_id = (SELECT auth.uid())
        )
    );

DROP POLICY IF EXISTS trips_delete_own ON public.trips;
CREATE POLICY trips_delete_own ON public.trips
    FOR DELETE TO authenticated
    USING ((SELECT auth.uid()) = user_id);

DROP TRIGGER IF EXISTS trg_trips_touch_updated_at ON public.trips;
CREATE TRIGGER trg_trips_touch_updated_at
    BEFORE UPDATE ON public.trips
    FOR EACH ROW
    EXECUTE FUNCTION public.touch_updated_at();

-- ── 5. Trip Sequential Line Items & 1-Trip Log Exclusivity (FEAT-03) ──

CREATE TABLE IF NOT EXISTS public.trip_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    trip_id UUID NOT NULL REFERENCES public.trips(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    item_order INT NOT NULL DEFAULT 0,
    item_type TEXT NOT NULL,
    title TEXT,
    fuel_log_id UUID REFERENCES public.fuel_logs(id) ON DELETE SET NULL,
    service_log_id UUID REFERENCES public.service_logs(id) ON DELETE SET NULL,
    expense_category TEXT,
    amount NUMERIC(10, 2) NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT trip_items_item_order_non_negative
        CHECK (item_order >= 0),
    CONSTRAINT trip_items_item_type_check
        CHECK (item_type IN ('location', 'fuel', 'service', 'expense')),
    CONSTRAINT trip_items_expense_category_check
        CHECK (
            expense_category IS NULL
            OR expense_category IN ('Parking', 'Food', 'Stay', 'Toll', 'Other')
        ),
    CONSTRAINT trip_items_amount_non_negative
        CHECK (amount >= 0)
);

CREATE INDEX IF NOT EXISTS idx_trip_items_trip_order
    ON public.trip_items(trip_id, item_order);

CREATE INDEX IF NOT EXISTS idx_trip_items_user
    ON public.trip_items(user_id);

CREATE UNIQUE INDEX IF NOT EXISTS idx_trip_items_unique_fuel_log
    ON public.trip_items(fuel_log_id)
    WHERE fuel_log_id IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_trip_items_unique_service_log
    ON public.trip_items(service_log_id)
    WHERE service_log_id IS NOT NULL;

ALTER TABLE public.trip_items ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.trip_items FROM PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.trip_items TO authenticated;

DROP POLICY IF EXISTS trip_items_select_own ON public.trip_items;
CREATE POLICY trip_items_select_own ON public.trip_items
    FOR SELECT TO authenticated
    USING ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS trip_items_insert_own ON public.trip_items;
CREATE POLICY trip_items_insert_own ON public.trip_items
    FOR INSERT TO authenticated
    WITH CHECK (
        (SELECT auth.uid()) = user_id
        AND EXISTS (
            SELECT 1
            FROM public.trips t
            WHERE t.id = trip_id
              AND t.user_id = (SELECT auth.uid())
        )
        AND (
            fuel_log_id IS NULL
            OR EXISTS (
                SELECT 1
                FROM public.fuel_logs fl
                WHERE fl.id = fuel_log_id
                  AND fl.user_id = (SELECT auth.uid())
            )
        )
        AND (
            service_log_id IS NULL
            OR EXISTS (
                SELECT 1
                FROM public.service_logs sl
                WHERE sl.id = service_log_id
                  AND sl.user_id = (SELECT auth.uid())
            )
        )
    );

DROP POLICY IF EXISTS trip_items_update_own ON public.trip_items;
CREATE POLICY trip_items_update_own ON public.trip_items
    FOR UPDATE TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK (
        (SELECT auth.uid()) = user_id
        AND EXISTS (
            SELECT 1
            FROM public.trips t
            WHERE t.id = trip_id
              AND t.user_id = (SELECT auth.uid())
        )
        AND (
            fuel_log_id IS NULL
            OR EXISTS (
                SELECT 1
                FROM public.fuel_logs fl
                WHERE fl.id = fuel_log_id
                  AND fl.user_id = (SELECT auth.uid())
            )
        )
        AND (
            service_log_id IS NULL
            OR EXISTS (
                SELECT 1
                FROM public.service_logs sl
                WHERE sl.id = service_log_id
                  AND sl.user_id = (SELECT auth.uid())
            )
        )
    );

DROP POLICY IF EXISTS trip_items_delete_own ON public.trip_items;
CREATE POLICY trip_items_delete_own ON public.trip_items
    FOR DELETE TO authenticated
    USING ((SELECT auth.uid()) = user_id);

DROP TRIGGER IF EXISTS trg_trip_items_touch_updated_at ON public.trip_items;
CREATE TRIGGER trg_trip_items_touch_updated_at
    BEFORE UPDATE ON public.trip_items
    FOR EACH ROW
    EXECUTE FUNCTION public.touch_updated_at();

-- ── 6. Remote DEV App Config Version Metadata (3.5.0 Build 35) ──

DO $$
BEGIN
    IF to_regclass('public.app_config') IS NOT NULL THEN
        UPDATE public.app_config
           SET latest_version = '3.5.0',
               latest_build = 35,
               min_supported_build = 26,
               is_critical = false,
               update_title = 'Tadren 3.5.0 Available',
               update_notes = 'Commercial Road Tax & Permits with smart expiry alerts, and end-to-end Trips Cost Builder & Tracker across Log, Marks, and Insights.',
               updated_at = now()
         WHERE platform = 'android';
    END IF;
END $$;
