-- Migration: Add creator_id and provider_id columns
-- Run this in Supabase SQL Editor if you see "column does not exist" errors
-- when posting tasks (after switching from requester to creator model).
--
-- ORDER MATTERS:
-- 1. TASKS first: add creator_id (policies reference it)
-- 2. TASK_SLOTS, OFFERS: add provider_id
-- 3. Recreate all policies at end

-- ============================================================
-- 1. TASKS: Add creator_id FIRST (other policies reference tasks.creator_id)
-- ============================================================

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'tasks' AND column_name = 'creator_id'
    ) THEN
        IF EXISTS (
            SELECT 1 FROM information_schema.columns
            WHERE table_schema = 'public' AND table_name = 'tasks' AND column_name = 'requester_id'
        ) THEN
            ALTER TABLE tasks ADD COLUMN creator_id UUID REFERENCES profiles(id) ON DELETE CASCADE;
            UPDATE tasks SET creator_id = requester_id WHERE creator_id IS NULL;
            ALTER TABLE tasks ALTER COLUMN creator_id SET NOT NULL;
            DROP POLICY IF EXISTS tasks_insert ON tasks;
            DROP POLICY IF EXISTS tasks_update ON tasks;
            DROP POLICY IF EXISTS slots_update ON task_slots;
            DROP POLICY IF EXISTS slots_insert ON task_slots;
            DROP POLICY IF EXISTS offers_update ON offers;
            DROP POLICY IF EXISTS offers_insert ON offers;
            DROP POLICY IF EXISTS proof_read ON proof_records;
            DROP POLICY IF EXISTS disputes_read ON disputes;
            DROP POLICY IF EXISTS chat_read ON chat_messages;
            ALTER TABLE tasks DROP COLUMN requester_id;
            CREATE INDEX IF NOT EXISTS idx_tasks_creator ON tasks(creator_id);
        ELSE
            ALTER TABLE tasks ADD COLUMN creator_id UUID REFERENCES profiles(id) ON DELETE CASCADE;
            UPDATE tasks SET creator_id = (SELECT id FROM profiles ORDER BY created_at ASC LIMIT 1)
                WHERE creator_id IS NULL;
            IF EXISTS (SELECT 1 FROM tasks WHERE creator_id IS NULL) THEN
                RAISE EXCEPTION 'Cannot backfill tasks.creator_id: no profiles exist.';
            END IF;
            ALTER TABLE tasks ALTER COLUMN creator_id SET NOT NULL;
            CREATE INDEX IF NOT EXISTS idx_tasks_creator ON tasks(creator_id);
        END IF;
    END IF;
END $$;

-- ============================================================
-- 1b. TASKS: Rename doer_payout → provider_payout
-- ============================================================
-- Old schema used doer_payout. create_task and app expect provider_payout.

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'tasks' AND column_name = 'provider_payout'
    ) THEN
        IF EXISTS (
            SELECT 1 FROM information_schema.columns
            WHERE table_schema = 'public' AND table_name = 'tasks' AND column_name = 'doer_payout'
        ) THEN
            ALTER TABLE tasks RENAME COLUMN doer_payout TO provider_payout;
        ELSE
            ALTER TABLE tasks ADD COLUMN provider_payout DOUBLE PRECISION NOT NULL DEFAULT 0.01 CHECK (provider_payout >= 0.01);
        END IF;
        CREATE INDEX IF NOT EXISTS idx_tasks_payout ON tasks(provider_payout);
    END IF;
END $$;

-- ============================================================
-- 2. TASK_SLOTS: Add provider_id
-- ============================================================

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'task_slots' AND column_name = 'provider_id'
    ) THEN
        IF EXISTS (
            SELECT 1 FROM information_schema.columns
            WHERE table_schema = 'public' AND table_name = 'task_slots' AND column_name = 'doer_id'
        ) THEN
            ALTER TABLE task_slots ADD COLUMN provider_id UUID REFERENCES profiles(id) ON DELETE CASCADE;
            UPDATE task_slots SET provider_id = doer_id WHERE provider_id IS NULL;
            ALTER TABLE task_slots ALTER COLUMN provider_id SET NOT NULL;
            -- Drop ALL policies that depend on task_slots.doer_id before dropping column
            DROP POLICY IF EXISTS slots_insert ON task_slots;
            DROP POLICY IF EXISTS slots_update ON task_slots;
            DROP POLICY IF EXISTS tasks_update ON tasks;
            DROP POLICY IF EXISTS disputes_read ON disputes;
            DROP POLICY IF EXISTS chat_read ON chat_messages;
            ALTER TABLE task_slots DROP COLUMN doer_id;
            CREATE POLICY slots_insert ON task_slots FOR INSERT WITH CHECK (auth.uid() = provider_id);
            CREATE POLICY slots_update ON task_slots FOR UPDATE USING (
                auth.uid() = provider_id OR auth.uid() IN (SELECT creator_id FROM tasks WHERE id = task_slots.task_id)
            );
        ELSE
            ALTER TABLE task_slots ADD COLUMN provider_id UUID REFERENCES profiles(id) ON DELETE CASCADE;
            UPDATE task_slots SET provider_id = (SELECT id FROM profiles ORDER BY created_at ASC LIMIT 1)
                WHERE provider_id IS NULL;
            ALTER TABLE task_slots ALTER COLUMN provider_id SET NOT NULL;
        END IF;
        CREATE INDEX IF NOT EXISTS idx_slots_provider ON task_slots(provider_id);
        IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'unique_provider_per_task') THEN
            ALTER TABLE task_slots ADD CONSTRAINT unique_provider_per_task UNIQUE (task_id, provider_id);
        END IF;
    END IF;
END $$;

-- ============================================================
-- 2. OFFERS: Add provider_id (must run before policy recreation)
-- ============================================================

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'offers' AND column_name = 'provider_id'
    ) THEN
        IF EXISTS (
            SELECT 1 FROM information_schema.columns
            WHERE table_schema = 'public' AND table_name = 'offers' AND column_name = 'doer_id'
        ) THEN
            ALTER TABLE offers ADD COLUMN provider_id UUID REFERENCES profiles(id) ON DELETE CASCADE;
            UPDATE offers SET provider_id = doer_id WHERE provider_id IS NULL;
            ALTER TABLE offers ALTER COLUMN provider_id SET NOT NULL;
            -- Drop policies that depend on offers.doer_id before dropping column
            DROP POLICY IF EXISTS offers_insert ON offers;
            DROP POLICY IF EXISTS offers_update ON offers;
            ALTER TABLE offers DROP COLUMN doer_id;
            CREATE POLICY offers_insert ON offers FOR INSERT WITH CHECK (auth.uid() = provider_id);
            CREATE POLICY offers_update ON offers FOR UPDATE USING (
                auth.uid() = provider_id OR auth.uid() IN (SELECT creator_id FROM tasks WHERE id = offers.task_id)
            );
        ELSE
            ALTER TABLE offers ADD COLUMN provider_id UUID REFERENCES profiles(id) ON DELETE CASCADE;
            UPDATE offers SET provider_id = (SELECT id FROM profiles ORDER BY created_at ASC LIMIT 1)
                WHERE provider_id IS NULL;
            ALTER TABLE offers ALTER COLUMN provider_id SET NOT NULL;
        END IF;
        CREATE INDEX IF NOT EXISTS idx_offers_provider ON offers(provider_id);
        IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'unique_offer_per_provider') THEN
            ALTER TABLE offers ADD CONSTRAINT unique_offer_per_provider UNIQUE (task_id, provider_id);
        END IF;
    END IF;
END $$;

-- ============================================================
-- 3. FIX: requester_id still exists, creator_id already added (partial run)
-- ============================================================
-- If migration partially ran: creator_id exists but requester_id remains.
-- Drop policies, drop requester_id, recreate policies.

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'tasks' AND column_name = 'requester_id')
       AND EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'tasks' AND column_name = 'creator_id')
    THEN
        DROP POLICY IF EXISTS tasks_insert ON tasks;
        DROP POLICY IF EXISTS tasks_update ON tasks;
        DROP POLICY IF EXISTS slots_update ON task_slots;
        DROP POLICY IF EXISTS offers_update ON offers;
        DROP POLICY IF EXISTS proof_read ON proof_records;
        DROP POLICY IF EXISTS disputes_read ON disputes;
        DROP POLICY IF EXISTS chat_read ON chat_messages;
        ALTER TABLE tasks DROP COLUMN requester_id;
        CREATE POLICY tasks_insert ON tasks FOR INSERT WITH CHECK (auth.uid() = creator_id);
        CREATE POLICY tasks_update ON tasks FOR UPDATE USING (
            auth.uid() = creator_id OR auth.uid() IN (SELECT provider_id FROM task_slots WHERE task_id = tasks.id)
        );
        CREATE POLICY slots_update ON task_slots FOR UPDATE USING (
            auth.uid() = provider_id OR auth.uid() IN (SELECT creator_id FROM tasks WHERE id = task_slots.task_id)
        );
        CREATE POLICY offers_update ON offers FOR UPDATE USING (
            auth.uid() = provider_id OR auth.uid() IN (SELECT creator_id FROM tasks WHERE id = offers.task_id)
        );
        CREATE POLICY proof_read ON proof_records FOR SELECT USING (
            auth.uid() = provider_id OR auth.uid() IN (SELECT creator_id FROM tasks WHERE id = proof_records.task_id)
        );
        CREATE POLICY disputes_read ON disputes FOR SELECT USING (
            auth.uid() = opened_by_id
            OR auth.uid() IN (SELECT creator_id FROM tasks WHERE id = disputes.task_id)
            OR auth.uid() IN (SELECT provider_id FROM task_slots WHERE id = disputes.slot_id)
        );
        CREATE POLICY chat_read ON chat_messages FOR SELECT USING (
            auth.uid() IN (SELECT creator_id FROM tasks WHERE id = chat_messages.task_id)
            OR auth.uid() IN (SELECT provider_id FROM task_slots WHERE task_id = chat_messages.task_id)
        );
        RAISE NOTICE 'Dropped requester_id and recreated RLS policies.';
    END IF;
END $$;

-- ============================================================
-- 4. PAYMENT_RECORDS: Add creator_id and provider_id
-- ============================================================

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'payment_records' AND column_name = 'creator_id'
    ) THEN
        ALTER TABLE payment_records ADD COLUMN creator_id UUID REFERENCES profiles(id);
        UPDATE payment_records pr SET creator_id = (
            SELECT t.creator_id FROM tasks t WHERE t.id = pr.task_id LIMIT 1
        ) WHERE creator_id IS NULL;
        -- If still null (e.g. task deleted), use first profile
        UPDATE payment_records SET creator_id = (SELECT id FROM profiles ORDER BY created_at ASC LIMIT 1)
            WHERE creator_id IS NULL;
        ALTER TABLE payment_records ALTER COLUMN creator_id SET NOT NULL;
        CREATE INDEX IF NOT EXISTS idx_payments_creator ON payment_records(creator_id);
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'payment_records' AND column_name = 'provider_id'
    ) THEN
        ALTER TABLE payment_records ADD COLUMN provider_id UUID REFERENCES profiles(id);
        -- Backfill from slot if slot_id exists
        UPDATE payment_records pr SET provider_id = (
            SELECT ts.provider_id FROM task_slots ts WHERE ts.id = pr.slot_id LIMIT 1
        ) WHERE pr.slot_id IS NOT NULL AND provider_id IS NULL;
        CREATE INDEX IF NOT EXISTS idx_payments_provider ON payment_records(provider_id);
    END IF;
END $$;

-- ============================================================
-- 5. PROOF_RECORDS: Add provider_id (proof_read policy references it)
-- ============================================================

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'proof_records' AND column_name = 'provider_id'
    ) THEN
        IF EXISTS (
            SELECT 1 FROM information_schema.columns
            WHERE table_schema = 'public' AND table_name = 'proof_records' AND column_name = 'doer_id'
        ) THEN
            ALTER TABLE proof_records ADD COLUMN provider_id UUID REFERENCES profiles(id);
            UPDATE proof_records SET provider_id = doer_id WHERE provider_id IS NULL;
            ALTER TABLE proof_records ALTER COLUMN provider_id SET NOT NULL;
            DROP POLICY IF EXISTS proof_read ON proof_records;
            DROP POLICY IF EXISTS proof_insert ON proof_records;
            ALTER TABLE proof_records DROP COLUMN doer_id;
        ELSE
            ALTER TABLE proof_records ADD COLUMN provider_id UUID REFERENCES profiles(id);
            UPDATE proof_records pr SET provider_id = (
                SELECT ts.provider_id FROM task_slots ts WHERE ts.id = pr.slot_id LIMIT 1
            ) WHERE provider_id IS NULL;
            UPDATE proof_records SET provider_id = (SELECT id FROM profiles ORDER BY created_at ASC LIMIT 1)
                WHERE provider_id IS NULL;
            ALTER TABLE proof_records ALTER COLUMN provider_id SET NOT NULL;
        END IF;
    END IF;
END $$;

-- ============================================================
-- 6. RECREATE POLICIES (if they were dropped but not recreated due to prior errors)
-- ============================================================
-- Run after task_slots and offers have provider_id. Ensures all policies exist.

DO $$
BEGIN
    -- Only run if provider_id exists in task_slots (migration steps 1-2 completed)
    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'task_slots' AND column_name = 'provider_id')
       AND EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'tasks' AND column_name = 'creator_id')
    THEN
        DROP POLICY IF EXISTS tasks_insert ON tasks;
        DROP POLICY IF EXISTS tasks_update ON tasks;
        CREATE POLICY tasks_insert ON tasks FOR INSERT WITH CHECK (auth.uid() = creator_id);
        CREATE POLICY tasks_update ON tasks FOR UPDATE USING (
            auth.uid() = creator_id OR auth.uid() IN (SELECT provider_id FROM task_slots WHERE task_id = tasks.id)
        );

        DROP POLICY IF EXISTS slots_insert ON task_slots;
        DROP POLICY IF EXISTS slots_update ON task_slots;
        CREATE POLICY slots_insert ON task_slots FOR INSERT WITH CHECK (auth.uid() = provider_id);
        CREATE POLICY slots_update ON task_slots FOR UPDATE USING (
            auth.uid() = provider_id OR auth.uid() IN (SELECT creator_id FROM tasks WHERE id = task_slots.task_id)
        );

        DROP POLICY IF EXISTS offers_insert ON offers;
        DROP POLICY IF EXISTS offers_update ON offers;
        CREATE POLICY offers_insert ON offers FOR INSERT WITH CHECK (auth.uid() = provider_id);
        CREATE POLICY offers_update ON offers FOR UPDATE USING (
            auth.uid() = provider_id OR auth.uid() IN (SELECT creator_id FROM tasks WHERE id = offers.task_id)
        );

        DROP POLICY IF EXISTS proof_read ON proof_records;
        DROP POLICY IF EXISTS proof_insert ON proof_records;
        CREATE POLICY proof_read ON proof_records FOR SELECT USING (
            auth.uid() = provider_id OR auth.uid() IN (SELECT creator_id FROM tasks WHERE id = proof_records.task_id)
        );
        CREATE POLICY proof_insert ON proof_records FOR INSERT WITH CHECK (auth.uid() = provider_id);

        DROP POLICY IF EXISTS disputes_read ON disputes;
        CREATE POLICY disputes_read ON disputes FOR SELECT USING (
            auth.uid() = opened_by_id
            OR auth.uid() IN (SELECT creator_id FROM tasks WHERE id = disputes.task_id)
            OR auth.uid() IN (SELECT provider_id FROM task_slots WHERE id = disputes.slot_id)
        );

        DROP POLICY IF EXISTS chat_read ON chat_messages;
        CREATE POLICY chat_read ON chat_messages FOR SELECT USING (
            auth.uid() IN (SELECT creator_id FROM tasks WHERE id = chat_messages.task_id)
            OR auth.uid() IN (SELECT provider_id FROM task_slots WHERE task_id = chat_messages.task_id)
        );

        RAISE NOTICE 'Policies recreated.';
    END IF;
END $$;

-- ============================================================
-- 7. Recreate create_task RPC (must use creator_id, not requester_id)
-- ============================================================
-- The old create_task may have p_doer_payout. Must DROP first (Postgres won't rename params).

DROP FUNCTION IF EXISTS create_task(text, double precision, timestamp with time zone, text, task_category, location_type, double precision, double precision, double precision, proof_requirement, integer, boolean);

CREATE OR REPLACE FUNCTION create_task(
    p_title TEXT,
    p_provider_payout DOUBLE PRECISION,
    p_complete_by_deadline TIMESTAMPTZ,
    p_description TEXT DEFAULT NULL,
    p_category task_category DEFAULT 'other',
    p_location_type location_type DEFAULT 'physical',
    p_latitude DOUBLE PRECISION DEFAULT NULL,
    p_longitude DOUBLE PRECISION DEFAULT NULL,
    p_radius_meters DOUBLE PRECISION DEFAULT NULL,
    p_proof_requirement proof_requirement DEFAULT 'photo',
    p_total_slots INTEGER DEFAULT 1,
    p_offers_enabled BOOLEAN DEFAULT TRUE
)
RETURNS tasks AS $$
DECLARE
    v_creator_id UUID := auth.uid();
    v_task tasks;
BEGIN
    IF v_creator_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    INSERT INTO profiles (id, email, display_name, university)
    SELECT u.id, COALESCE(u.email, ''), COALESCE(u.raw_user_meta_data->>'display_name', 'User'), split_part(COALESCE(u.email, ''), '@', 2)
    FROM auth.users u
    WHERE u.id = v_creator_id
    ON CONFLICT (id) DO NOTHING;

    INSERT INTO tasks (
        creator_id, title, description, category, provider_payout,
        location_type, latitude, longitude, radius_meters,
        complete_by_deadline, proof_requirement, total_slots, offers_enabled
    )
    VALUES (
        v_creator_id, p_title, p_description, p_category, p_provider_payout,
        p_location_type, p_latitude, p_longitude, p_radius_meters,
        p_complete_by_deadline, p_proof_requirement, p_total_slots, p_offers_enabled
    )
    RETURNING * INTO v_task;

    RETURN v_task;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
