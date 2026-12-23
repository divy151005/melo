"""SQLite persistence layer with versioned, idempotent migrations.

Uses Python's built-in sqlite3 in WAL mode with foreign keys enabled so MELO
runs reliably with zero extra database setup locally. See
migrations/001_subscriptions_postgres.sql for the matching PostgreSQL schema
when migrating to managed Postgres in production.
"""

from __future__ import annotations

import os
import sqlite3
from contextlib import contextmanager
from datetime import datetime, timezone
from pathlib import Path
from typing import Iterator

DEFAULT_DB_PATH = str(Path(__file__).resolve().parent / "data" / "melo.db")


def utc_now() -> datetime:
    return datetime.now(timezone.utc)


def utc_now_iso() -> str:
    return utc_now().isoformat()


def parse_utc_iso(value: str | None) -> datetime | None:
    if not value:
        return None
    normalized = value.replace("Z", "+00:00")
    dt = datetime.fromisoformat(normalized)
    if dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


def get_db_path() -> str:
    return os.getenv("MELO_DB_PATH", DEFAULT_DB_PATH)


def _connect(db_path: str | None = None) -> sqlite3.Connection:
    path = db_path or get_db_path()
    if path != ":memory:":
        Path(path).parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(path, timeout=15.0, isolation_level=None, check_same_thread=False)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON;")
    if path != ":memory:":
        conn.execute("PRAGMA journal_mode = WAL;")
        conn.execute("PRAGMA synchronous = NORMAL;")
    return conn


@contextmanager
def db_connection(db_path: str | None = None) -> Iterator[sqlite3.Connection]:
    """Yields a SQLite connection; caller can use `with db_transaction(conn):`."""
    conn = _connect(db_path)
    try:
        yield conn
    finally:
        conn.close()


@contextmanager
def db_transaction(conn: sqlite3.Connection) -> Iterator[sqlite3.Connection]:
    """Atomic IMMEDIATE transaction to guard idempotent payment/webhook writes."""
    conn.execute("BEGIN IMMEDIATE;")
    try:
        yield conn
        conn.execute("COMMIT;")
    except Exception:
        conn.execute("ROLLBACK;")
        raise


MIGRATION_001_SQL = """
CREATE TABLE IF NOT EXISTS users (
    id TEXT PRIMARY KEY,
    email TEXT NOT NULL UNIQUE COLLATE NOCASE,
    password_hash TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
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
    features_json TEXT NOT NULL DEFAULT '[]',
    is_active INTEGER NOT NULL DEFAULT 1,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS subscriptions (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    plan_id TEXT NOT NULL,
    provider TEXT NOT NULL CHECK (provider IN ('razorpay', 'google_play', 'apple_app_store')),
    provider_subscription_id TEXT NOT NULL,
    status TEXT NOT NULL CHECK (
        status IN ('FREE', 'PENDING', 'ACTIVE', 'PAST_DUE', 'CANCELLED', 'EXPIRED', 'REFUNDED')
    ),
    start_date TEXT,
    expiry_date TEXT,
    next_billing_date TEXT,
    grace_period_until TEXT,
    auto_renew INTEGER NOT NULL DEFAULT 1,
    cancel_at_period_end INTEGER NOT NULL DEFAULT 0,
    cancelled_at TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
    FOREIGN KEY (plan_id) REFERENCES subscription_plans (id),
    UNIQUE (provider, provider_subscription_id)
);

CREATE INDEX IF NOT EXISTS idx_subscriptions_user_id ON subscriptions (user_id);
CREATE INDEX IF NOT EXISTS idx_subscriptions_status ON subscriptions (status);
CREATE INDEX IF NOT EXISTS idx_subscriptions_user_updated ON subscriptions (user_id, updated_at DESC);

CREATE TABLE IF NOT EXISTS payment_transactions (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    subscription_id TEXT,
    provider TEXT NOT NULL CHECK (provider IN ('razorpay', 'google_play', 'apple_app_store')),
    provider_payment_id TEXT NOT NULL,
    provider_order_id TEXT,
    amount_minor INTEGER NOT NULL,
    currency TEXT NOT NULL DEFAULT 'INR',
    status TEXT NOT NULL,
    event_type TEXT,
    payment_date TEXT NOT NULL,
    created_at TEXT NOT NULL,
    FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
    FOREIGN KEY (subscription_id) REFERENCES subscriptions (id) ON DELETE SET NULL,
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
    received_at TEXT NOT NULL,
    processed_at TEXT,
    UNIQUE (provider, provider_event_id)
);

CREATE INDEX IF NOT EXISTS idx_webhook_events_type ON webhook_events (provider, event_type);

CREATE TABLE IF NOT EXISTS subscription_audit_logs (
    id TEXT PRIMARY KEY,
    user_id TEXT,
    subscription_id TEXT,
    actor TEXT NOT NULL,
    action TEXT NOT NULL,
    details_json TEXT NOT NULL DEFAULT '{}',
    created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_audit_logs_user ON subscription_audit_logs (user_id, created_at DESC);
"""


def init_db(db_path: str | None = None) -> None:
    """Create tables and run any pending schema migrations idempotently."""
    with db_connection(db_path) as conn:
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS schema_migrations (
                version TEXT PRIMARY KEY,
                applied_at TEXT NOT NULL
            );
            """
        )
        row = conn.execute(
            "SELECT version FROM schema_migrations WHERE version = ?",
            ("001_subscriptions",),
        ).fetchone()
        if row is None:
            with db_transaction(conn):
                for statement in MIGRATION_001_SQL.split(";"):
                    stmt = statement.strip()
                    if stmt:
                        conn.execute(stmt)
                conn.execute(
                    "INSERT INTO schema_migrations (version, applied_at) VALUES (?, ?)",
                    ("001_subscriptions", utc_now_iso()),
                )
