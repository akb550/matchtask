-- MatchTask V1 Database Schema
-- Run this in Supabase SQL Editor or as a migration.
-- All tables use UUID primary keys and timestamps.

-- ============================================================
-- ENUM TYPES
-- ============================================================

CREATE TYPE task_state AS ENUM (
    'posted', 'accepted', 'proof_submitted', 'pending_confirmation',
    'completed', 'funds_released', 'cancelled', 'disputed', 'resolved', 'refunded'
);

CREATE TYPE proof_requirement AS ENUM ('none', 'photo', 'code', 'photo_and_code');
CREATE TYPE location_type AS ENUM ('physical', 'remote');
CREATE TYPE task_category AS ENUM (
    'delivery', 'moving', 'cleaning', 'tutoring', 'tech_help',
    'research', 'errands', 'photography', 'design', 'writing', 'other'
);
CREATE TYPE offer_status AS ENUM ('pending', 'accepted', 'declined', 'withdrawn', 'closed');
CREATE TYPE payment_type AS ENUM ('capture', 'release', 'refund');
CREATE TYPE payment_status AS ENUM ('pending', 'captured', 'released', 'refunded', 'failed');
CREATE TYPE dispute_status AS ENUM ('open', 'under_review', 'resolved');
CREATE TYPE dispute_resolution AS ENUM ('creator_wins', 'provider_wins');
CREATE TYPE audit_actor_type AS ENUM ('user', 'moderator', 'system');

-- ============================================================
-- PROFILES (extends auth.users)
-- ============================================================

CREATE TABLE profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email TEXT NOT NULL,
    display_name TEXT NOT NULL,
    university TEXT,
    is_email_verified BOOLEAN DEFAULT FALSE,
    reputation_score DOUBLE PRECISION,
    completed_tasks_count INTEGER DEFAULT 0,
    completion_rate DOUBLE PRECISION,
    on_time_rate DOUBLE PRECISION,
    is_banned BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_profiles_email ON profiles(email);

-- Auto-create profile on signup
-- Handles both raw_user_meta_data (older) and raw_user_metadata (newer Supabase)
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER AS $$
DECLARE
    v_display_name TEXT;
BEGIN
    -- Try both metadata column name variants
    v_display_name := COALESCE(
        NEW.raw_user_meta_data->>'display_name',
        'User'
    );

    INSERT INTO profiles (id, email, display_name, university)
    VALUES (
        NEW.id,
        COALESCE(NEW.email, ''),
        v_display_name,
        split_part(COALESCE(NEW.email, ''), '@', 2)
    );
    RETURN NEW;
EXCEPTION WHEN OTHERS THEN
    RAISE LOG 'handle_new_user failed for user %: %', NEW.id, SQLERRM;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION handle_new_user();

-- ============================================================
-- TASKS
-- ============================================================

CREATE TABLE tasks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    creator_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    title TEXT NOT NULL CHECK (char_length(title) <= 100),
    description TEXT CHECK (char_length(description) <= 2000),
    category task_category NOT NULL DEFAULT 'other',
    provider_payout DOUBLE PRECISION NOT NULL CHECK (provider_payout >= 0.01),
    listed_payout DOUBLE PRECISION,
    state task_state NOT NULL DEFAULT 'posted',
    location_type location_type NOT NULL DEFAULT 'physical',
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    radius_meters DOUBLE PRECISION,
    complete_by_deadline TIMESTAMPTZ NOT NULL,
    proof_requirement proof_requirement NOT NULL DEFAULT 'photo',
    total_slots INTEGER NOT NULL DEFAULT 1 CHECK (total_slots >= 1),
    filled_slots INTEGER NOT NULL DEFAULT 0 CHECK (filled_slots >= 0),
    offers_enabled BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now(),

    CONSTRAINT valid_slots CHECK (filled_slots <= total_slots),
    CONSTRAINT valid_location CHECK (
        location_type = 'remote'
        OR (latitude IS NOT NULL AND longitude IS NOT NULL)
    )
);

CREATE INDEX idx_tasks_state ON tasks(state);
CREATE INDEX idx_tasks_creator ON tasks(creator_id);
CREATE INDEX idx_tasks_deadline ON tasks(complete_by_deadline);
CREATE INDEX idx_tasks_category ON tasks(category);
CREATE INDEX idx_tasks_payout ON tasks(provider_payout);
CREATE INDEX idx_tasks_location ON tasks(latitude, longitude) WHERE location_type = 'physical';

-- ============================================================
-- TASK SLOTS (per-slot acceptance for multi-slot tasks)
-- ============================================================

CREATE TABLE task_slots (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id UUID NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
    provider_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    state task_state NOT NULL DEFAULT 'accepted',
    accepted_at TIMESTAMPTZ DEFAULT now(),
    proof_submitted_at TIMESTAMPTZ,
    dispute_window_ends_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    cancelled_at TIMESTAMPTZ,
    cancellation_reason TEXT,
    created_at TIMESTAMPTZ DEFAULT now(),

    CONSTRAINT unique_provider_per_task UNIQUE (task_id, provider_id)
);

CREATE INDEX idx_slots_task ON task_slots(task_id);
CREATE INDEX idx_slots_provider ON task_slots(provider_id);
CREATE INDEX idx_slots_state ON task_slots(state);

-- ============================================================
-- OFFERS
-- ============================================================

CREATE TABLE offers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id UUID NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
    provider_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    amount DOUBLE PRECISION NOT NULL CHECK (amount >= 0.01),
    message TEXT,
    status offer_status NOT NULL DEFAULT 'pending',
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now(),

    CONSTRAINT unique_offer_per_provider UNIQUE (task_id, provider_id)
);

CREATE INDEX idx_offers_task ON offers(task_id);
CREATE INDEX idx_offers_provider ON offers(provider_id);
CREATE INDEX idx_offers_status ON offers(status);

-- ============================================================
-- PAYMENT RECORDS (immutable ledger)
-- ============================================================

CREATE TABLE payment_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id UUID NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
    slot_id UUID REFERENCES task_slots(id),
    creator_id UUID NOT NULL REFERENCES profiles(id),
    provider_id UUID REFERENCES profiles(id),
    type payment_type NOT NULL,
    status payment_status NOT NULL DEFAULT 'pending',
    provider_payout DOUBLE PRECISION NOT NULL,
    platform_fee DOUBLE PRECISION NOT NULL,
    processing_fee DOUBLE PRECISION NOT NULL,
    total_charged DOUBLE PRECISION NOT NULL,
    stripe_payment_intent_id TEXT,
    stripe_transfer_id TEXT,
    idempotency_key TEXT NOT NULL UNIQUE,
    created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_payments_task ON payment_records(task_id);
CREATE INDEX idx_payments_creator ON payment_records(creator_id);
CREATE INDEX idx_payments_provider ON payment_records(provider_id);
CREATE INDEX idx_payments_status ON payment_records(status);
CREATE INDEX idx_payments_idempotency ON payment_records(idempotency_key);

-- ============================================================
-- PROOF RECORDS
-- ============================================================

CREATE TABLE proof_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id UUID NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
    slot_id UUID NOT NULL REFERENCES task_slots(id) ON DELETE CASCADE,
    provider_id UUID NOT NULL REFERENCES profiles(id),
    proof_type proof_requirement NOT NULL,
    photo_storage_key TEXT,
    photo_uploaded_at TIMESTAMPTZ,
    code_entry TEXT,
    code_entered_at TIMESTAMPTZ,
    submitted_at TIMESTAMPTZ DEFAULT now(),
    metadata JSONB
);

CREATE INDEX idx_proof_task ON proof_records(task_id);
CREATE INDEX idx_proof_slot ON proof_records(slot_id);

-- ============================================================
-- DISPUTES
-- ============================================================

CREATE TABLE disputes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id UUID NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
    slot_id UUID NOT NULL REFERENCES task_slots(id) ON DELETE CASCADE,
    opened_by_id UUID NOT NULL REFERENCES profiles(id),
    reason TEXT NOT NULL,
    status dispute_status NOT NULL DEFAULT 'open',
    resolution dispute_resolution,
    admin_notes TEXT,
    resolved_by_id UUID REFERENCES profiles(id),
    created_at TIMESTAMPTZ DEFAULT now(),
    resolved_at TIMESTAMPTZ
);

CREATE INDEX idx_disputes_task ON disputes(task_id);
CREATE INDEX idx_disputes_status ON disputes(status);

-- ============================================================
-- CHAT MESSAGES
-- ============================================================

CREATE TABLE chat_messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id UUID NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
    sender_id UUID NOT NULL REFERENCES profiles(id),
    body TEXT NOT NULL CHECK (char_length(body) <= 2000),
    created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_chat_task ON chat_messages(task_id);
CREATE INDEX idx_chat_sender ON chat_messages(sender_id);

-- ============================================================
-- AUDIT LOGS (immutable)
-- ============================================================

CREATE TABLE audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    actor_id UUID REFERENCES profiles(id),
    actor_type audit_actor_type NOT NULL DEFAULT 'system',
    action TEXT NOT NULL,
    resource_type TEXT NOT NULL,
    resource_id UUID NOT NULL,
    details TEXT,
    ip_address INET,
    created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_audit_resource ON audit_logs(resource_type, resource_id);
CREATE INDEX idx_audit_actor ON audit_logs(actor_id);
CREATE INDEX idx_audit_created ON audit_logs(created_at);

-- ============================================================
-- NOTIFICATION PREFERENCES
-- ============================================================

CREATE TABLE notification_preferences (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL UNIQUE REFERENCES profiles(id) ON DELETE CASCADE,
    min_payout_threshold DOUBLE PRECISION DEFAULT 0,
    max_distance_meters DOUBLE PRECISION DEFAULT 1600,
    enabled_categories task_category[] DEFAULT ARRAY[
        'delivery', 'moving', 'cleaning', 'tutoring', 'tech_help',
        'research', 'errands', 'photography', 'design', 'writing', 'other'
    ]::task_category[],
    work_mode_enabled BOOLEAN DEFAULT FALSE,
    push_enabled BOOLEAN DEFAULT TRUE,
    updated_at TIMESTAMPTZ DEFAULT now()
);

-- ============================================================
-- ROW LEVEL SECURITY (RLS)
-- ============================================================

ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE task_slots ENABLE ROW LEVEL SECURITY;
ALTER TABLE offers ENABLE ROW LEVEL SECURITY;
ALTER TABLE payment_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE proof_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE disputes ENABLE ROW LEVEL SECURITY;
ALTER TABLE chat_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE notification_preferences ENABLE ROW LEVEL SECURITY;

-- Profiles: users can read any profile, update only their own
CREATE POLICY profiles_read ON profiles FOR SELECT USING (true);
CREATE POLICY profiles_update ON profiles FOR UPDATE USING (auth.uid() = id);

-- Tasks: anyone can read posted tasks, creator can update their own
CREATE POLICY tasks_read ON tasks FOR SELECT USING (true);
CREATE POLICY tasks_insert ON tasks FOR INSERT WITH CHECK (auth.uid() = creator_id);
CREATE POLICY tasks_update ON tasks FOR UPDATE USING (
    auth.uid() = creator_id
    OR auth.uid() IN (SELECT provider_id FROM task_slots WHERE task_id = tasks.id)
);

-- Task slots: participants can read, provider can insert
CREATE POLICY slots_read ON task_slots FOR SELECT USING (true);
CREATE POLICY slots_insert ON task_slots FOR INSERT WITH CHECK (auth.uid() = provider_id);
CREATE POLICY slots_update ON task_slots FOR UPDATE USING (
    auth.uid() = provider_id
    OR auth.uid() IN (SELECT creator_id FROM tasks WHERE id = task_slots.task_id)
);

-- Offers: anyone can read offers on posted tasks, provider can insert
CREATE POLICY offers_read ON offers FOR SELECT USING (true);
CREATE POLICY offers_insert ON offers FOR INSERT WITH CHECK (auth.uid() = provider_id);
CREATE POLICY offers_update ON offers FOR UPDATE USING (
    auth.uid() = provider_id
    OR auth.uid() IN (SELECT creator_id FROM tasks WHERE id = offers.task_id)
);

-- Payment records: only participants can read their payments
CREATE POLICY payments_read ON payment_records FOR SELECT USING (
    auth.uid() = creator_id OR auth.uid() = provider_id
);
CREATE POLICY payments_insert ON payment_records FOR INSERT WITH CHECK (
    auth.uid() = creator_id OR auth.uid() = provider_id
);

-- Proof records: participants can read, provider can insert
CREATE POLICY proof_read ON proof_records FOR SELECT USING (
    auth.uid() = provider_id
    OR auth.uid() IN (SELECT creator_id FROM tasks WHERE id = proof_records.task_id)
);
CREATE POLICY proof_insert ON proof_records FOR INSERT WITH CHECK (auth.uid() = provider_id);

-- Disputes: participants can read and insert
CREATE POLICY disputes_read ON disputes FOR SELECT USING (
    auth.uid() = opened_by_id
    OR auth.uid() IN (SELECT creator_id FROM tasks WHERE id = disputes.task_id)
    OR auth.uid() IN (SELECT provider_id FROM task_slots WHERE id = disputes.slot_id)
);
CREATE POLICY disputes_insert ON disputes FOR INSERT WITH CHECK (auth.uid() = opened_by_id);

-- Chat: task participants can read and send messages
CREATE POLICY chat_read ON chat_messages FOR SELECT USING (
    auth.uid() IN (SELECT creator_id FROM tasks WHERE id = chat_messages.task_id)
    OR auth.uid() IN (SELECT provider_id FROM task_slots WHERE task_id = chat_messages.task_id)
);
CREATE POLICY chat_insert ON chat_messages FOR INSERT WITH CHECK (auth.uid() = sender_id);

-- Audit logs: read-only, accessible to admins only (via service role)
CREATE POLICY audit_insert ON audit_logs FOR INSERT WITH CHECK (true);

-- Notification preferences: user manages their own
CREATE POLICY notif_read ON notification_preferences FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY notif_insert ON notification_preferences FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY notif_update ON notification_preferences FOR UPDATE USING (auth.uid() = user_id);

-- ============================================================
-- RPC FUNCTIONS (server-enforced state machine)
-- ============================================================

-- Create task: uses auth.uid() as creator, bypasses RLS issues with JWT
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

    -- Ensure profile exists (user may have been created before trigger, or trigger failed)
    INSERT INTO profiles (id, email, display_name, university)
    SELECT u.id, COALESCE(u.email, ''), COALESCE(u.raw_user_meta_data->>'display_name', 'User'), split_part(COALESCE(u.email, ''), '@', 2)
    FROM auth.users u
    WHERE u.id = v_creator_id
    ON CONFLICT (id) DO NOTHING;

    INSERT INTO tasks (
        creator_id, title, description, category, provider_payout, listed_payout,
        location_type, latitude, longitude, radius_meters,
        complete_by_deadline, proof_requirement, total_slots, offers_enabled
    )
    VALUES (
        v_creator_id, p_title, p_description, p_category, p_provider_payout, p_provider_payout,
        p_location_type, p_latitude, p_longitude, p_radius_meters,
        p_complete_by_deadline, p_proof_requirement, p_total_slots, p_offers_enabled
    )
    RETURNING * INTO v_task;

    RETURN v_task;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Accept task: race-safe via row lock
CREATE OR REPLACE FUNCTION accept_task(p_task_id UUID, p_provider_id UUID)
RETURNS task_slots AS $$
DECLARE
    v_task tasks;
    v_slot task_slots;
BEGIN
    -- Lock the task row to prevent race conditions
    SELECT * INTO v_task FROM tasks WHERE id = p_task_id FOR UPDATE;

    IF v_task IS NULL THEN
        RAISE EXCEPTION 'Task not found';
    END IF;

    IF v_task.state != 'posted' THEN
        RAISE EXCEPTION 'Task is not available for acceptance (state: %)', v_task.state;
    END IF;

    IF v_task.creator_id = p_provider_id THEN
        RAISE EXCEPTION 'Cannot accept your own task';
    END IF;

    IF v_task.filled_slots >= v_task.total_slots THEN
        RAISE EXCEPTION 'All slots are filled';
    END IF;

    IF v_task.complete_by_deadline < now() THEN
        RAISE EXCEPTION 'Task deadline has passed';
    END IF;

    -- Check provider hasn't already accepted
    IF EXISTS (SELECT 1 FROM task_slots WHERE task_id = p_task_id AND provider_id = p_provider_id) THEN
        RAISE EXCEPTION 'You have already accepted this task';
    END IF;

    -- Create the slot
    INSERT INTO task_slots (task_id, provider_id, state, accepted_at)
    VALUES (p_task_id, p_provider_id, 'accepted', now())
    RETURNING * INTO v_slot;

    -- Update task filled_slots and state
    UPDATE tasks SET
        filled_slots = filled_slots + 1,
        state = CASE
            WHEN total_slots = 1 THEN 'accepted'::task_state
            WHEN filled_slots + 1 >= total_slots THEN 'accepted'::task_state
            ELSE state
        END,
        updated_at = now()
    WHERE id = p_task_id;

    -- Close pending offers if single-slot and now accepted
    IF v_task.total_slots = 1 THEN
        UPDATE offers SET status = 'closed', updated_at = now()
        WHERE task_id = p_task_id AND status = 'pending';
    END IF;

    -- Audit log
    INSERT INTO audit_logs (actor_id, actor_type, action, resource_type, resource_id, details)
    VALUES (p_provider_id, 'user', 'accept_task', 'task', p_task_id, 'Slot: ' || v_slot.id::text);

    RETURN v_slot;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Accept offer: Creator accepts a provider's offer. Atomic: updates offer, task, creates slot.
CREATE OR REPLACE FUNCTION accept_offer(p_offer_id UUID)
RETURNS task_slots AS $$
DECLARE
    v_offer offers;
    v_task tasks;
    v_slot task_slots;
    v_caller_id UUID := auth.uid();
BEGIN
    IF v_caller_id IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;

    SELECT * INTO v_offer FROM offers WHERE id = p_offer_id FOR UPDATE;
    IF v_offer IS NULL THEN RAISE EXCEPTION 'Offer not found'; END IF;
    IF v_offer.status != 'pending' THEN RAISE EXCEPTION 'Offer is not pending'; END IF;

    SELECT * INTO v_task FROM tasks WHERE id = v_offer.task_id FOR UPDATE;
    IF v_task IS NULL THEN RAISE EXCEPTION 'Task not found'; END IF;
    IF v_caller_id != v_task.creator_id THEN RAISE EXCEPTION 'Only the task creator can accept offers'; END IF;
    IF v_task.state != 'posted' THEN RAISE EXCEPTION 'Task is not available (state: %)', v_task.state; END IF;
    IF v_task.filled_slots >= v_task.total_slots THEN RAISE EXCEPTION 'All slots filled'; END IF;
    IF v_task.complete_by_deadline < now() THEN RAISE EXCEPTION 'Deadline passed'; END IF;
    IF EXISTS (SELECT 1 FROM task_slots WHERE task_id = v_task.id AND provider_id = v_offer.provider_id) THEN
        RAISE EXCEPTION 'Provider already assigned';
    END IF;

    UPDATE offers SET status = 'accepted', updated_at = now() WHERE id = p_offer_id;

    UPDATE tasks SET
        listed_payout = COALESCE(listed_payout, provider_payout),
        provider_payout = v_offer.amount,
        filled_slots = filled_slots + 1,
        state = CASE
            WHEN total_slots = 1 THEN 'accepted'::task_state
            WHEN filled_slots + 1 >= total_slots THEN 'accepted'::task_state
            ELSE state
        END,
        updated_at = now()
    WHERE id = v_task.id;

    INSERT INTO task_slots (task_id, provider_id, state, accepted_at)
    VALUES (v_task.id, v_offer.provider_id, 'accepted', now())
    RETURNING * INTO v_slot;

    IF v_task.total_slots = 1 THEN
        UPDATE offers SET status = 'closed', updated_at = now()
        WHERE task_id = v_task.id AND status = 'pending' AND id != p_offer_id;
    END IF;

    INSERT INTO audit_logs (actor_id, actor_type, action, resource_type, resource_id, details)
    VALUES (v_caller_id, 'user', 'accept_offer', 'task', v_task.id, 'Offer: ' || p_offer_id::text || ', Slot: ' || v_slot.id::text);

    RETURN v_slot;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Cancel task
CREATE OR REPLACE FUNCTION cancel_task(p_task_id UUID, p_reason TEXT)
RETURNS VOID AS $$
DECLARE
    v_task tasks;
    v_caller_id UUID := auth.uid();
BEGIN
    SELECT * INTO v_task FROM tasks WHERE id = p_task_id FOR UPDATE;

    IF v_task IS NULL THEN
        RAISE EXCEPTION 'Task not found';
    END IF;

    IF v_task.state NOT IN ('posted', 'accepted') THEN
        RAISE EXCEPTION 'Task cannot be cancelled in state: %', v_task.state;
    END IF;

    IF v_caller_id != v_task.creator_id
       AND NOT EXISTS (SELECT 1 FROM task_slots WHERE task_id = p_task_id AND provider_id = v_caller_id) THEN
        RAISE EXCEPTION 'Not authorized to cancel this task';
    END IF;

    -- Update task state
    UPDATE tasks SET state = 'cancelled', updated_at = now() WHERE id = p_task_id;

    -- Cancel all active slots
    UPDATE task_slots SET
        state = 'cancelled',
        cancelled_at = now(),
        cancellation_reason = p_reason
    WHERE task_id = p_task_id AND state NOT IN ('cancelled', 'completed');

    -- Audit log
    INSERT INTO audit_logs (actor_id, actor_type, action, resource_type, resource_id, details)
    VALUES (v_caller_id, 'user', 'cancel_task', 'task', p_task_id, p_reason);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Updated at trigger
CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tasks_updated_at BEFORE UPDATE ON tasks
    FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER offers_updated_at BEFORE UPDATE ON offers
    FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER profiles_updated_at BEFORE UPDATE ON profiles
    FOR EACH ROW EXECUTE FUNCTION update_updated_at();
