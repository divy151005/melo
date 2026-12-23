"""Single authoritative entitlement engine for MELO Plus.

Every backend feature that needs to gate MELO Plus benefits must call
`get_user_entitlement(conn, user_id)` or depend on `require_melo_plus`.
Safety, reporting, blocking, emergency guidance, and core anonymous chats
must NEVER be gated behind this check.
"""

from __future__ import annotations

import json
import sqlite3
from datetime import timedelta

from fastapi import Depends, HTTPException, status

from auth import AuthUser, get_current_user
from db import db_connection, db_transaction, parse_utc_iso, utc_now, utc_now_iso
from subscriptions.config import (
    DEFAULT_BASIC_FEATURES,
    DEFAULT_PLUS_FEATURES,
    SubscriptionConfig,
    load_subscription_config,
)
from subscriptions.models import (
    BillingInterval,
    EntitlementResponse,
    PaymentProvider,
    SubscriptionStatus,
)

STATUS_LABELS: dict[SubscriptionStatus, str] = {
    SubscriptionStatus.FREE: "MELO Basic",
    SubscriptionStatus.PENDING: "Payment Pending",
    SubscriptionStatus.ACTIVE: "MELO Plus Active",
    SubscriptionStatus.PAST_DUE: "Payment Past Due",
    SubscriptionStatus.CANCELLED: "Subscription Cancelled",
    SubscriptionStatus.EXPIRED: "Subscription Expired",
    SubscriptionStatus.REFUNDED: "Subscription Refunded",
}


def management_url_for(provider: str | None, config: SubscriptionConfig) -> str | None:
    if provider == PaymentProvider.RAZORPAY.value:
        return config.razorpay_management_url
    if provider == PaymentProvider.GOOGLE_PLAY.value:
        return config.google_play_management_url
    if provider == PaymentProvider.APPLE_APP_STORE.value:
        return config.apple_management_url
    return None


def _is_row_currently_entitled(row: sqlite3.Row, now_dt) -> tuple[bool, bool]:
    """Return (is_premium, should_mark_expired)."""
    st = SubscriptionStatus(row["status"])
    expiry = parse_utc_iso(row["expiry_date"])
    grace_until = parse_utc_iso(row["grace_period_until"])

    if st == SubscriptionStatus.ACTIVE:
        if expiry is not None and expiry <= now_dt:
            return False, True
        return True, False

    if st == SubscriptionStatus.CANCELLED:
        # Cancelled users keep already-paid access until expiry_date.
        if expiry is not None and expiry > now_dt:
            return True, False
        return False, True

    if st == SubscriptionStatus.PAST_DUE:
        # Allow temporary access only inside the explicit grace period.
        if grace_until is not None and grace_until > now_dt:
            return True, False
        return False, True

    # FREE, PENDING, EXPIRED, REFUNDED never unlock MELO Plus.
    return False, False


def _select_best_subscription_row(
    conn: sqlite3.Connection,
    user_id: str,
) -> tuple[sqlite3.Row | None, bool]:
    """Pick the authoritative subscription row and expire stale rows safely."""
    rows = conn.execute(
        """
        SELECT s.*, p.name AS plan_name, p.billing_interval, p.features_json
        FROM subscriptions s
        JOIN subscription_plans p ON p.id = s.plan_id
        WHERE s.user_id = ?
        ORDER BY s.updated_at DESC, s.created_at DESC
        """,
        (user_id,),
    ).fetchall()

    if not rows:
        return None, False

    now_dt = utc_now()
    now_iso = now_dt.isoformat()
    to_expire: list[str] = []
    entitled_rows: list[sqlite3.Row] = []
    fallback_row: sqlite3.Row | None = None

    for row in rows:
        is_entitled, should_expire = _is_row_currently_entitled(row, now_dt)
        if should_expire and row["status"] != SubscriptionStatus.EXPIRED.value:
            to_expire.append(row["id"])
        if is_entitled:
            entitled_rows.append(row)
        elif fallback_row is None:
            fallback_row = row

    if to_expire:
        with db_transaction(conn):
            for sub_id in to_expire:
                conn.execute(
                    """
                    UPDATE subscriptions
                    SET status = ?, auto_renew = 0, updated_at = ?
                    WHERE id = ? AND status IN ('ACTIVE', 'CANCELLED', 'PAST_DUE')
                    """,
                    (SubscriptionStatus.EXPIRED.value, now_iso, sub_id),
                )
        # Re-read the selected row after expiring stale rows so status is exact.
        rows = conn.execute(
            """
            SELECT s.*, p.name AS plan_name, p.billing_interval, p.features_json
            FROM subscriptions s
            JOIN subscription_plans p ON p.id = s.plan_id
            WHERE s.user_id = ?
            ORDER BY s.updated_at DESC, s.created_at DESC
            """,
            (user_id,),
        ).fetchall()
        entitled_rows = []
        fallback_row = None
        for row in rows:
            is_entitled, _ = _is_row_currently_entitled(row, now_dt)
            if is_entitled:
                entitled_rows.append(row)
            elif fallback_row is None:
                fallback_row = row

    if entitled_rows:
        # Prefer active over cancelled/past_due if multiple records exist across providers.
        entitled_rows.sort(
            key=lambda r: (
                0 if r["status"] == SubscriptionStatus.ACTIVE.value else 1,
                r["expiry_date"] or "",
            ),
        )
        return entitled_rows[0], True

    return fallback_row, False


def get_user_entitlement(
    conn: sqlite3.Connection,
    user_id: str,
    config: SubscriptionConfig | None = None,
) -> EntitlementResponse:
    cfg = config or load_subscription_config()
    now_iso = utc_now_iso()
    row, is_premium = _select_best_subscription_row(conn, user_id)

    if row is None:
        return EntitlementResponse(
            tier="MELO Basic",
            is_premium=False,
            status=SubscriptionStatus.FREE,
            display_status=STATUS_LABELS[SubscriptionStatus.FREE],
            unlocked_features=list(DEFAULT_BASIC_FEATURES),
            can_cancel=False,
            last_checked_at=now_iso,
        )

    st = SubscriptionStatus(row["status"])
    try:
        plan_features = json.loads(row["features_json"] or "[]")
        if not isinstance(plan_features, list):
            plan_features = list(DEFAULT_PLUS_FEATURES)
    except json.JSONDecodeError:
        plan_features = list(DEFAULT_PLUS_FEATURES)

    features = (
        list(DEFAULT_BASIC_FEATURES) + plan_features if is_premium else list(DEFAULT_BASIC_FEATURES)
    )
    can_cancel = bool(
        is_premium
        and row["auto_renew"]
        and not row["cancel_at_period_end"]
        and st in {SubscriptionStatus.ACTIVE, SubscriptionStatus.PAST_DUE}
    )

    return EntitlementResponse(
        tier="MELO Plus" if is_premium else "MELO Basic",
        is_premium=is_premium,
        status=st,
        display_status=STATUS_LABELS[st],
        plan_id=row["plan_id"],
        plan_name=row["plan_name"],
        billing_interval=BillingInterval(row["billing_interval"]),
        provider=PaymentProvider(row["provider"]),
        provider_subscription_id=row["provider_subscription_id"],
        start_date=row["start_date"],
        expiry_date=row["expiry_date"],
        next_billing_date=row["next_billing_date"],
        grace_period_until=row["grace_period_until"],
        auto_renew=bool(row["auto_renew"]),
        cancel_at_period_end=bool(row["cancel_at_period_end"]),
        cancelled_at=row["cancelled_at"],
        management_url=management_url_for(row["provider"], cfg),
        unlocked_features=features,
        can_cancel=can_cancel,
        last_checked_at=now_iso,
    )


def default_period_end(interval: str, from_dt=None):
    base = from_dt or utc_now()
    if interval == BillingInterval.ANNUAL.value:
        return base + timedelta(days=365)
    return base + timedelta(days=30)


def require_melo_plus(user: AuthUser = Depends(get_current_user)) -> EntitlementResponse:
    """Reusable FastAPI guard for future MELO Plus-only backend endpoints."""
    with db_connection() as conn:
        entitlement = get_user_entitlement(conn, user.id)
    if not entitlement.is_premium:
        raise HTTPException(
            status_code=status.HTTP_402_PAYMENT_REQUIRED,
            detail="This feature requires an active MELO Plus subscription.",
        )
    return entitlement
