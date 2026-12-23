-- PostgreSQL schema migration for MELO subscriptions (001_subscriptions).
-- Matches server/db.py (SQLite) for future migration to managed PostgreSQL
-- (e.g. Render Postgres, Supabase, RDS). All timestamps are stored in UTC.

CREATE TABLE IF NOT EXISTS users (
    id TEXT PRIMARY KEY,
    email TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS subscription_plans (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    tier TEXT NOT NULL DEFAULT 'MELO Plus',
    billing_interval TEXT NOT NULL CHECK (billing_interval IN ('monthly', 'annual')),
    amount_minor INTEGER NOT NULL CHECK (amount_minor > 0),
    currency TEXT NOT NULL DEFAULT 'INR',
    provider TEXT NOT NULL DEFAULT 'razorpay',
    provider_plan_id TEXT,
    description TEXT NOT NULL DEFAULT '',
    features_json JSONB NOT NULL DEFAULT '[]'::jsonb,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS subscriptions (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    plan_id TEXT NOT NULL REFERENCES subscription_plans (id),
    provider TEXT NOT NULL CHECK (provider IN ('razorpay', 'google_play', 'apple_app_store')),
    provider_subscription_id TEXT NOT NULL,
    status TEXT NOT NULL CHECK (
        status IN ('FREE', 'PENDING', 'ACTIVE', 'PAST_DUE', 'CANCELLED', 'EXPIRED', 'REFUNDED')
    ),
    start_date TIMESTAMPTZ,
    expiry_date TIMESTAMPTZ,
    next_billing_date TIMESTAMPTZ,
    grace_period_until TIMESTAMPTZ,
    auto_renew BOOLEAN NOT NULL DEFAULT TRUE,
    cancel_at_period_end BOOLEAN NOT NULL DEFAULT FALSE,
    cancelled_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (provider, provider_subscription_id)
);

CREATE INDEX IF NOT EXISTS idx_subscriptions_user_id ON subscriptions (user_id);
CREATE INDEX IF NOT EXISTS idx_subscriptions_status ON subscriptions (status);
CREATE INDEX IF NOT EXISTS idx_subscriptions_user_updated ON subscriptions (user_id, updated_at DESC);

CREATE TABLE IF NOT EXISTS payment_transactions (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    subscription_id TEXT REFERENCES subscriptions (id) ON DELETE SET NULL,
    provider TEXT NOT NULL CHECK (provider IN ('razorpay', 'google_play', 'apple_app_store')),
    provider_payment_id TEXT NOT NULL,
    provider_order_id TEXT,
    amount_minor INTEGER NOT NULL,
    currency TEXT NOT NULL DEFAULT 'INR',
    status TEXT NOT NULL,
    event_type TEXT,
    payment_date TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (provider, provider_payment_id)
);

CREATE INDEX IF NOT EXISTS idx_transactions_user_date ON payment_transactions (user_id, payment_date DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_subscription ON payment_transactions (subscription_id);

CREATE TABLE IF NOT EXISTS webhook_events (
    id TEXT PRIMARY KEY,
    provider TEXT NOT NULL,
    provider_event_id TEXT NOT NULL,
    event_type TEXT NOT NULL,
    payload_sha256 TEXT NOT NULL,
    processing_status TEXT NOT NULL CHECK (
        processing_status IN ('RECEIVED', 'PROCESSED', 'IGNORED', 'FAILED')
    ),
    error_message TEXT,
    received_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    processed_at TIMESTAMPTZ,
    UNIQUE (provider, provider_event_id)
);

CREATE INDEX IF NOT EXISTS idx_webhook_events_type ON webhook_events (provider, event_type);

CREATE TABLE IF NOT EXISTS subscription_audit_logs (
    id TEXT PRIMARY KEY,
    user_id TEXT,
    subscription_id TEXT,
    actor TEXT NOT NULL,
    action TEXT NOT NULL,
    details_json JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_audit_logs_user ON subscription_audit_logs (user_id, created_at DESC);
