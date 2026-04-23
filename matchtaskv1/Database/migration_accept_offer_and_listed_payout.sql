-- Migration: Add accept_offer RPC and listed_payout for original price display
-- REQUIRED: Run this entire file in Supabase SQL Editor before the app will work correctly.
-- Enables creator to accept offers (task status updates), preserves original price for UI.

-- 1. Add listed_payout to tasks (original posted price; preserved when offer changes it)
ALTER TABLE tasks ADD COLUMN IF NOT EXISTS listed_payout DOUBLE PRECISION;
UPDATE tasks SET listed_payout = provider_payout WHERE listed_payout IS NULL;
ALTER TABLE tasks ALTER COLUMN listed_payout SET DEFAULT NULL;

-- 2. Update create_task to set listed_payout on new tasks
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

-- 3. accept_offer RPC: Creator accepts a provider's offer. Atomic: updates offer, task, creates slot.
CREATE OR REPLACE FUNCTION accept_offer(p_offer_id UUID)
RETURNS task_slots AS $$
DECLARE
    v_offer offers;
    v_task tasks;
    v_slot task_slots;
    v_caller_id UUID := auth.uid();
BEGIN
    IF v_caller_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    -- Fetch and lock the offer
    SELECT * INTO v_offer FROM offers WHERE id = p_offer_id FOR UPDATE;
    IF v_offer IS NULL THEN
        RAISE EXCEPTION 'Offer not found';
    END IF;

    IF v_offer.status != 'pending' THEN
        RAISE EXCEPTION 'Offer is not pending (status: %)', v_offer.status;
    END IF;

    -- Fetch and lock the task
    SELECT * INTO v_task FROM tasks WHERE id = v_offer.task_id FOR UPDATE;
    IF v_task IS NULL THEN
        RAISE EXCEPTION 'Task not found';
    END IF;

    -- Caller must be the task creator
    IF v_caller_id != v_task.creator_id THEN
        RAISE EXCEPTION 'Only the task creator can accept offers';
    END IF;

    IF v_task.state != 'posted' THEN
        RAISE EXCEPTION 'Task is not available for acceptance (state: %)', v_task.state;
    END IF;

    IF v_task.filled_slots >= v_task.total_slots THEN
        RAISE EXCEPTION 'All slots are filled';
    END IF;

    IF v_task.complete_by_deadline < now() THEN
        RAISE EXCEPTION 'Task deadline has passed';
    END IF;

    IF EXISTS (SELECT 1 FROM task_slots WHERE task_id = v_task.id AND provider_id = v_offer.provider_id) THEN
        RAISE EXCEPTION 'Provider has already been assigned to this task';
    END IF;

    -- 1. Update offer status
    UPDATE offers SET status = 'accepted', updated_at = now() WHERE id = p_offer_id;

    -- 2. Update task: preserve listed_payout (original), set provider_payout to offer amount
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

    -- 3. Create task slot
    INSERT INTO task_slots (task_id, provider_id, state, accepted_at)
    VALUES (v_task.id, v_offer.provider_id, 'accepted', now())
    RETURNING * INTO v_slot;

    -- 4. Close other pending offers (single-slot)
    IF v_task.total_slots = 1 THEN
        UPDATE offers SET status = 'closed', updated_at = now()
        WHERE task_id = v_task.id AND status = 'pending' AND id != p_offer_id;
    END IF;

    -- Audit log
    INSERT INTO audit_logs (actor_id, actor_type, action, resource_type, resource_id, details)
    VALUES (v_caller_id, 'user', 'accept_offer', 'task', v_task.id, 'Offer: ' || p_offer_id::text || ', Slot: ' || v_slot.id::text);

    RETURN v_slot;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
