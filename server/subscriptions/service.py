"""Core subscription service orchestrating DB, adapters, webhooks, and entitlements."""

from __future__ import annotations

import hashlib
import json
import sqlite3
import uuid
from datetime import timedelta
from typing import Any

from fastapi import HTTPException, status

from db import db_connection, db_transaction, parse_utc_iso, utc_now, utc_now_iso
from subscriptions.config import (
    DEFAULT_BASIC_FEATURES,
    DEFAULT_PLUS_FEATURES,
    SubscriptionConfig,
    load_subscription_config,
)
from subscriptions.entitlement import default_period_end, get_user_entitlement
from subscriptions.models import (
    BillingInterval,
    CreateSubscriptionResponse,
    EntitlementResponse,
    PaymentProvider,
    PlansListResponse,
    SubscriptionPlanResponse,
    SubscriptionStatus,
    TransactionItem,
    TransactionsResponse,
    format_amount,
)
from subscriptions.providers.apple_storekit_adapter import AppleStoreKitAdapter
from subscriptions.providers.base import (
    NormalizedWebhookEvent,
    PaymentProviderAdapter,
    PaymentProviderError,
    PaymentProviderNotConfigured,
)
from subscriptions.providers.google_play_adapter import GooglePlayBillingAdapter
from subscriptions.providers.razorpay_adapter import RazorpayAdapter


def _audit(
    conn: sqlite3.Connection,
    *,
    user_id: str | None,
    subscription_id: str | None,
    actor: str,
    action: str,
    details: dict[str, Any] | None = None,
) -> None:
    conn.execute(
        """
        INSERT INTO subscription_audit_logs (id, user_id, subscription_id, actor, action, details_json, created_at)
        VALUES (?, ?, ?, ?, ?, ?, ?)
        """,
        (
            uuid.uuid4().hex,
            user_id,
            subscription_id,
            actor,
            action,
            json.dumps(details or {}, sort_keys=True),
            utc_now_iso(),
        ),
    )


def _record_transaction(
    conn: sqlite3.Connection,
    *,
    user_id: str,
    subscription_id: str | None,
    provider: str,
    provider_payment_id: str,
    provider_order_id: str | None,
    amount_minor: int,
    currency: str,
    payment_status: str,
    event_type: str | None,
    payment_date: str | None = None,
) -> None:
    now_iso = utc_now_iso()
    conn.execute(
        """
        INSERT INTO payment_transactions (
            id, user_id, subscription_id, provider, provider_payment_id,
            provider_order_id, amount_minor, currency, status, event_type,
            payment_date, created_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(provider, provider_payment_id) DO UPDATE SET
            status = excluded.status,
            event_type = COALESCE(excluded.event_type, payment_transactions.event_type)
        """,
        (
            uuid.uuid4().hex,
            user_id,
            subscription_id,
            provider,
            provider_payment_id,
            provider_order_id,
            amount_minor,
            currency,
            payment_status,
            event_type,
            payment_date or now_iso,
            now_iso,
        ),
    )


class SubscriptionService:
    def __init__(
        self,
        config: SubscriptionConfig | None = None,
        adapters: dict[PaymentProvider, PaymentProviderAdapter] | None = None,
    ) -> None:
        self._config = config or load_subscription_config()
        self._adapters: dict[PaymentProvider, PaymentProviderAdapter] = adapters or {
            PaymentProvider.RAZORPAY: RazorpayAdapter(self._config),
            PaymentProvider.GOOGLE_PLAY: GooglePlayBillingAdapter(),
            PaymentProvider.APPLE_APP_STORE: AppleStoreKitAdapter(),
        }

    def get_adapter(self, provider: PaymentProvider) -> PaymentProviderAdapter:
        adapter = self._adapters.get(provider)
        if adapter is None:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Unsupported payment provider: {provider.value}",
            )
        return adapter

    def seed_plans(self) -> None:
        """Upsert configured plans from environment variables into the DB."""
        now_iso = utc_now_iso()
        with db_connection() as conn:
            with db_transaction(conn):
                for seed in self._config.plan_seeds():
                    conn.execute(
                        """
                        INSERT INTO subscription_plans (
                            id, name, tier, billing_interval, amount_minor, currency,
                            provider, provider_plan_id, description, features_json,
                            is_active, created_at, updated_at
                        ) VALUES (?, ?, 'MELO Plus', ?, ?, ?, ?, ?, ?, ?, 1, ?, ?)
                        ON CONFLICT(id) DO UPDATE SET
                            name = excluded.name,
                            billing_interval = excluded.billing_interval,
                            amount_minor = excluded.amount_minor,
                            currency = excluded.currency,
                            provider = excluded.provider,
                            provider_plan_id = excluded.provider_plan_id,
                            description = excluded.description,
                            features_json = excluded.features_json,
                            is_active = 1,
                            updated_at = excluded.updated_at
                        """,
                        (
                            seed.id,
                            seed.name,
                            seed.billing_interval,
                            seed.amount_minor,
                            seed.currency,
                            seed.provider,
                            seed.provider_plan_id,
                            seed.description,
                            json.dumps(seed.features),
                            now_iso,
                            now_iso,
                        ),
                    )

    def list_plans(self) -> PlansListResponse:
        self.seed_plans()
        can_charge, _ = self._config.can_charge_mode()
        with db_connection() as conn:
            rows = conn.execute(
                """
                SELECT * FROM subscription_plans
                WHERE is_active = 1
                ORDER BY amount_minor ASC
                """
            ).fetchall()

        plans: list[SubscriptionPlanResponse] = []
        for row in rows:
            interval = BillingInterval(row["billing_interval"])
            display_price = format_amount(row["amount_minor"], row["currency"])
            period_label = "per month" if interval == BillingInterval.MONTHLY else "per year"
            renewal_terms = (
                f"Renews automatically at {display_price}/{ 'month' if interval == BillingInterval.MONTHLY else 'year' }. "
                "Cancel anytime before your next billing date."
            )
            features = json.loads(row["features_json"] or "[]")
            available = bool(can_charge and row["provider_plan_id"])
            plans.append(
                SubscriptionPlanResponse(
                    id=row["id"],
                    name=row["name"],
                    tier=row["tier"],
                    billing_interval=interval,
                    amount_minor=row["amount_minor"],
                    display_price=display_price,
                    currency=row["currency"],
                    billing_period_label=period_label,
                    renewal_terms=renewal_terms,
                    description=row["description"],
                    features=features,
                    provider=PaymentProvider(row["provider"]),
                    available_for_checkout=available,
                )
            )

        return PlansListResponse(
            basic_features=list(DEFAULT_BASIC_FEATURES),
            plus_features=list(DEFAULT_PLUS_FEATURES),
            safety_always_free_note=(
                "Reporting, blocking, emergency guidance, essential safety tools, and "
                "basic anonymous conversations are always free for everyone."
            ),
            payments_mode=self._config.payments_mode,
            razorpay_configured=can_charge,
            terms_url=self._config.terms_url,
            privacy_url=self._config.privacy_url,
            plans=plans,
        )

    def get_entitlement(self, user_id: str) -> EntitlementResponse:
        with db_connection() as conn:
            return get_user_entitlement(conn, user_id, self._config)

    async def create_subscription(
        self,
        *,
        user_id: str,
        user_email: str,
        plan_id: str,
        provider: PaymentProvider,
    ) -> CreateSubscriptionResponse:
        self.seed_plans()
        with db_connection() as conn:
            plan = conn.execute(
                "SELECT * FROM subscription_plans WHERE id = ? AND is_active = 1",
                (plan_id,),
            ).fetchone()
            if plan is None:
                raise HTTPException(
                    status_code=status.HTTP_404_NOT_FOUND,
                    detail="Selected subscription plan was not found.",
                )
            current = get_user_entitlement(conn, user_id, self._config)
            if current.is_premium and current.status == SubscriptionStatus.ACTIVE:
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail="You already have an active MELO Plus subscription.",
                )

        adapter = self.get_adapter(provider)
        try:
            created = await adapter.create_subscription(
                user_id=user_id,
                user_email=user_email,
                plan_id=plan["id"],
                provider_plan_id=plan["provider_plan_id"] or "",
                billing_interval=plan["billing_interval"],
                amount_minor=plan["amount_minor"],
                currency=plan["currency"],
                plan_name=plan["name"],
            )
        except PaymentProviderNotConfigured as exc:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE
                if provider == PaymentProvider.RAZORPAY
                else status.HTTP_501_NOT_IMPLEMENTED,
                detail=str(exc),
            ) from exc
        except PaymentProviderError as exc:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Unable to start payment checkout right now. Please try again shortly.",
            ) from exc

        sub_id = uuid.uuid4().hex
        now_iso = utc_now_iso()
        with db_connection() as conn:
            with db_transaction(conn):
                conn.execute(
                    """
                    INSERT INTO subscriptions (
                        id, user_id, plan_id, provider, provider_subscription_id,
                        status, auto_renew, cancel_at_period_end, created_at, updated_at
                    ) VALUES (?, ?, ?, ?, ?, ?, 1, 0, ?, ?)
                    """,
                    (
                        sub_id,
                        user_id,
                        plan["id"],
                        provider.value,
                        created.provider_subscription_id,
                        SubscriptionStatus.PENDING.value,
                        now_iso,
                        now_iso,
                    ),
                )
                _audit(
                    conn,
                    user_id=user_id,
                    subscription_id=sub_id,
                    actor=f"user:{user_id}",
                    action="subscription_created_pending",
                    details={
                        "provider": provider.value,
                        "plan_id": plan["id"],
                        "provider_subscription_id": created.provider_subscription_id,
                        "mode": self._config.payments_mode,
                    },
                )

        return CreateSubscriptionResponse(
            subscription_id=sub_id,
            provider=provider,
            provider_subscription_id=created.provider_subscription_id,
            status=SubscriptionStatus.PENDING,
            plan_id=plan["id"],
            plan_name=plan["name"],
            amount_minor=plan["amount_minor"],
            display_price=format_amount(plan["amount_minor"], plan["currency"]),
            currency=plan["currency"],
            billing_interval=BillingInterval(plan["billing_interval"]),
            payments_mode=self._config.payments_mode,
            checkout_payload=created.checkout_payload,
        )

    async def verify_payment(
        self,
        *,
        user_id: str,
        provider: PaymentProvider,
        provider_subscription_id: str,
        provider_payment_id: str,
        signature: str,
    ) -> EntitlementResponse:
        with db_connection() as conn:
            sub = conn.execute(
                """
                SELECT s.*, p.billing_interval, p.amount_minor, p.currency
                FROM subscriptions s
                JOIN subscription_plans p ON p.id = s.plan_id
                WHERE s.user_id = ? AND s.provider = ? AND s.provider_subscription_id = ?
                """,
                (user_id, provider.value, provider_subscription_id),
            ).fetchone()
        if sub is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Subscription not found for this account.",
            )

        adapter = self.get_adapter(provider)
        if not adapter.verify_payment_signature(
            provider_subscription_id=provider_subscription_id,
            provider_payment_id=provider_payment_id,
            signature=signature,
        ):
            with db_connection() as conn:
                with db_transaction(conn):
                    _audit(
                        conn,
                        user_id=user_id,
                        subscription_id=sub["id"],
                        actor=f"user:{user_id}",
                        action="payment_signature_invalid",
                        details={
                            "provider": provider.value,
                            "provider_payment_id": provider_payment_id,
                        },
                    )
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Payment verification failed. Your subscription has not been activated.",
            )

        # Never trust client callback alone: re-verify directly with the provider API.
        try:
            payment_snap = await adapter.fetch_payment(provider_payment_id)
            sub_snap = await adapter.fetch_subscription(provider_subscription_id)
        except PaymentProviderError as exc:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Payment could not be confirmed with the payment provider yet. Please refresh shortly.",
            ) from exc

        confirmed_payment = payment_snap.status in {"captured", "authorized"}
        if (
            payment_snap.provider_subscription_id
            and payment_snap.provider_subscription_id != provider_subscription_id
        ):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Payment does not belong to this subscription.",
            )

        now_dt = utc_now()
        now_iso = now_dt.isoformat()
        start_date = sub_snap.current_start or now_iso
        expiry_date = sub_snap.current_end or default_period_end(
            sub["billing_interval"], parse_utc_iso(start_date) or now_dt
        ).isoformat()
        next_billing = sub_snap.charge_at or expiry_date

        new_status = (
            SubscriptionStatus.ACTIVE
            if confirmed_payment and sub_snap.raw_status in {"active", "authenticated", "charged"}
            else SubscriptionStatus.PENDING
        )

        with db_connection() as conn:
            with db_transaction(conn):
                _record_transaction(
                    conn,
                    user_id=user_id,
                    subscription_id=sub["id"],
                    provider=provider.value,
                    provider_payment_id=provider_payment_id,
                    provider_order_id=payment_snap.order_id,
                    amount_minor=payment_snap.amount_minor or sub["amount_minor"],
                    currency=payment_snap.currency or sub["currency"],
                    payment_status=payment_snap.status,
                    event_type="client_verify",
                    payment_date=payment_snap.paid_at or now_iso,
                )
                if new_status == SubscriptionStatus.ACTIVE:
                    conn.execute(
                        """
                        UPDATE subscriptions
                        SET status = ?, start_date = ?, expiry_date = ?, next_billing_date = ?,
                            grace_period_until = NULL, auto_renew = 1, cancel_at_period_end = 0,
                            updated_at = ?
                        WHERE id = ?
                        """,
                        (
                            SubscriptionStatus.ACTIVE.value,
                            start_date,
                            expiry_date,
                            next_billing,
                            now_iso,
                            sub["id"],
                        ),
                    )
                _audit(
                    conn,
                    user_id=user_id,
                    subscription_id=sub["id"],
                    actor=f"user:{user_id}",
                    action="payment_verified"
                    if new_status == SubscriptionStatus.ACTIVE
                    else "payment_verification_pending",
                    details={
                        "provider_payment_id": provider_payment_id,
                        "payment_status": payment_snap.status,
                        "provider_sub_status": sub_snap.raw_status,
                    },
                )
            return get_user_entitlement(conn, user_id, self._config)

    async def cancel_subscription(
        self, *, user_id: str, cancel_at_cycle_end: bool = True
    ) -> EntitlementResponse:
        with db_connection() as conn:
            sub = conn.execute(
                """
                SELECT * FROM subscriptions
                WHERE user_id = ? AND status IN ('ACTIVE', 'PAST_DUE')
                ORDER BY updated_at DESC LIMIT 1
                """,
                (user_id,),
            ).fetchone()
        if sub is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="No active subscription found to cancel.",
            )

        provider = PaymentProvider(sub["provider"])
        adapter = self.get_adapter(provider)
        try:
            snap = await adapter.cancel_subscription(
                sub["provider_subscription_id"], cancel_at_cycle_end=cancel_at_cycle_end
            )
        except PaymentProviderError as exc:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Could not cancel automatic renewal right now. Please try again.",
            ) from exc

        now_iso = utc_now_iso()
        expiry_date = snap.current_end or sub["expiry_date"]
        with db_connection() as conn:
            with db_transaction(conn):
                conn.execute(
                    """
                    UPDATE subscriptions
                    SET status = ?, auto_renew = 0, cancel_at_period_end = ?,
                        cancelled_at = ?, next_billing_date = NULL, expiry_date = ?,
                        updated_at = ?
                    WHERE id = ?
                    """,
                    (
                        SubscriptionStatus.CANCELLED.value,
                        1 if cancel_at_cycle_end else 0,
                        now_iso,
                        expiry_date,
                        now_iso,
                        sub["id"],
                    ),
                )
                _audit(
                    conn,
                    user_id=user_id,
                    subscription_id=sub["id"],
                    actor=f"user:{user_id}",
                    action="subscription_cancelled",
                    details={"cancel_at_cycle_end": cancel_at_cycle_end},
                )
            return get_user_entitlement(conn, user_id, self._config)

    async def refresh_entitlement(self, *, user_id: str) -> EntitlementResponse:
        with db_connection() as conn:
            sub = conn.execute(
                """
                SELECT s.*, p.billing_interval FROM subscriptions s
                JOIN subscription_plans p ON p.id = s.plan_id
                WHERE s.user_id = ?
                ORDER BY s.updated_at DESC LIMIT 1
                """,
                (user_id,),
            ).fetchone()

        if sub is not None and sub["status"] in {"PENDING", "ACTIVE", "PAST_DUE"}:
            provider = PaymentProvider(sub["provider"])
            adapter = self.get_adapter(provider)
            try:
                snap = await adapter.fetch_subscription(sub["provider_subscription_id"])
                self._sync_snapshot(sub["id"], sub["billing_interval"], snap)
            except PaymentProviderError:
                # Fall back to current authoritative DB state if provider is temporarily unreachable.
                pass

        return self.get_entitlement(user_id)

    def _sync_snapshot(self, sub_id: str, billing_interval: str, snap) -> None:
        mapped = {
            "created": SubscriptionStatus.PENDING,
            "authenticated": SubscriptionStatus.PENDING,
            "active": SubscriptionStatus.ACTIVE,
            "charged": SubscriptionStatus.ACTIVE,
            "pending": SubscriptionStatus.PAST_DUE,
            "halted": SubscriptionStatus.PAST_DUE,
            "cancelled": SubscriptionStatus.CANCELLED,
            "completed": SubscriptionStatus.EXPIRED,
            "expired": SubscriptionStatus.EXPIRED,
        }.get(snap.raw_status)
        if mapped is None:
            return
        now_dt = utc_now()
        now_iso = now_dt.isoformat()
        with db_connection() as conn:
            with db_transaction(conn):
                existing = conn.execute(
                    "SELECT * FROM subscriptions WHERE id = ?", (sub_id,)
                ).fetchone()
                if existing is None:
                    return
                expiry = snap.current_end or existing["expiry_date"]
                if mapped == SubscriptionStatus.ACTIVE and not expiry:
                    expiry = default_period_end(billing_interval, now_dt).isoformat()
                grace = (
                    (now_dt + timedelta(days=self._config.grace_period_days)).isoformat()
                    if mapped == SubscriptionStatus.PAST_DUE
                    else None
                )
                conn.execute(
                    """
                    UPDATE subscriptions
                    SET status = ?,
                        start_date = COALESCE(?, start_date),
                        expiry_date = COALESCE(?, expiry_date),
                        next_billing_date = ?,
                        grace_period_until = ?,
                        auto_renew = ?,
                        updated_at = ?
                    WHERE id = ?
                    """,
                    (
                        mapped.value,
                        snap.current_start,
                        expiry,
                        snap.charge_at if mapped == SubscriptionStatus.ACTIVE else None,
                        grace,
                        1 if snap.auto_renew else 0,
                        now_iso,
                        sub_id,
                    ),
                )

    def get_transactions(self, *, user_id: str) -> TransactionsResponse:
        with db_connection() as conn:
            rows = conn.execute(
                """
                SELECT * FROM payment_transactions
                WHERE user_id = ?
                ORDER BY payment_date DESC, created_at DESC
                LIMIT 100
                """,
                (user_id,),
            ).fetchall()
        items = [
            TransactionItem(
                id=row["id"],
                subscription_id=row["subscription_id"],
                provider=PaymentProvider(row["provider"]),
                provider_payment_id=row["provider_payment_id"],
                amount_minor=row["amount_minor"],
                display_amount=format_amount(row["amount_minor"], row["currency"]),
                currency=row["currency"],
                status=row["status"],
                event_type=row["event_type"],
                payment_date=row["payment_date"],
            )
            for row in rows
        ]
        return TransactionsResponse(transactions=items)

    def process_razorpay_webhook(
        self,
        *,
        raw_body: bytes,
        headers: dict[str, str],
        signature: str,
    ) -> dict[str, Any]:
        adapter = self.get_adapter(PaymentProvider.RAZORPAY)
        if not adapter.verify_webhook_signature(raw_body=raw_body, signature=signature):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Invalid webhook signature.",
            )
        try:
            payload = json.loads(raw_body.decode("utf-8"))
        except Exception as exc:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Malformed webhook payload.",
            ) from exc

        event = adapter.parse_webhook_event(headers=headers, payload=payload, raw_body=raw_body)
        return self._apply_webhook_event(event, raw_body)

    def _apply_webhook_event(
        self, event: NormalizedWebhookEvent, raw_body: bytes
    ) -> dict[str, Any]:
        payload_hash = hashlib.sha256(raw_body).hexdigest()
        now_dt = utc_now()
        now_iso = now_dt.isoformat()

        with db_connection() as conn:
            with db_transaction(conn):
                dup = conn.execute(
                    """
                    SELECT id, processing_status FROM webhook_events
                    WHERE provider = ? AND provider_event_id = ?
                    """,
                    (event.provider, event.event_id),
                ).fetchone()
                if dup is not None:
                    return {
                        "received": True,
                        "duplicate": True,
                        "event_id": event.event_id,
                    }

                event_row_id = uuid.uuid4().hex
                conn.execute(
                    """
                    INSERT INTO webhook_events (
                        id, provider, provider_event_id, event_type,
                        payload_sha256, processing_status, received_at
                    ) VALUES (?, ?, ?, ?, ?, 'RECEIVED', ?)
                    """,
                    (
                        event_row_id,
                        event.provider,
                        event.event_id,
                        event.event_type,
                        payload_hash,
                        now_iso,
                    ),
                )

                sub = None
                if event.provider_subscription_id:
                    sub = conn.execute(
                        """
                        SELECT s.*, p.billing_interval, p.amount_minor, p.currency
                        FROM subscriptions s
                        JOIN subscription_plans p ON p.id = s.plan_id
                        WHERE s.provider = ? AND s.provider_subscription_id = ?
                        """,
                        (event.provider, event.provider_subscription_id),
                    ).fetchone()
                elif event.provider_payment_id:
                    sub = conn.execute(
                        """
                        SELECT s.*, p.billing_interval, p.amount_minor, p.currency
                        FROM payment_transactions t
                        JOIN subscriptions s ON s.id = t.subscription_id
                        JOIN subscription_plans p ON p.id = s.plan_id
                        WHERE t.provider = ? AND t.provider_payment_id = ?
                        """,
                        (event.provider, event.provider_payment_id),
                    ).fetchone()

                if sub is None:
                    conn.execute(
                        """
                        UPDATE webhook_events
                        SET processing_status = 'IGNORED', processed_at = ?,
                            error_message = 'No matching subscription found'
                        WHERE id = ?
                        """,
                        (now_iso, event_row_id),
                    )
                    return {"received": True, "processed": False, "reason": "unknown_subscription"}

                et = event.event_type
                if event.provider_payment_id:
                    _record_transaction(
                        conn,
                        user_id=sub["user_id"],
                        subscription_id=sub["id"],
                        provider=event.provider,
                        provider_payment_id=event.provider_payment_id,
                        provider_order_id=event.provider_order_id,
                        amount_minor=event.amount_minor or sub["amount_minor"],
                        currency=event.currency or sub["currency"],
                        payment_status=self._tx_status_for_event(et, event.payment_status),
                        event_type=et,
                        payment_date=now_iso,
                    )

                self._transition_from_webhook(conn, sub, event, now_dt)

                conn.execute(
                    """
                    UPDATE webhook_events
                    SET processing_status = 'PROCESSED', processed_at = ?
                    WHERE id = ?
                    """,
                    (now_iso, event_row_id),
                )
                _audit(
                    conn,
                    user_id=sub["user_id"],
                    subscription_id=sub["id"],
                    actor=f"webhook:{event.provider}",
                    action=f"webhook_{et}",
                    details={
                        "event_id": event.event_id,
                        "provider_payment_id": event.provider_payment_id,
                    },
                )

        return {"received": True, "processed": True, "event_id": event.event_id, "event_type": et}

    @staticmethod
    def _tx_status_for_event(event_type: str, fallback: str | None) -> str:
        if event_type in {"subscription.charged", "subscription.activated"}:
            return "captured"
        if event_type == "payment.failed":
            return "failed"
        if event_type in {"refund.processed", "refund.created"}:
            return "refunded"
        if "dispute" in event_type or "chargeback" in event_type:
            return "chargeback"
        return fallback or "recorded"

    def _transition_from_webhook(
        self,
        conn: sqlite3.Connection,
        sub: sqlite3.Row,
        event: NormalizedWebhookEvent,
        now_dt,
    ) -> None:
        now_iso = now_dt.isoformat()
        et = event.event_type
        sub_id = sub["id"]

        if et in {"subscription.authenticated"}:
            # Mandate authorised, not yet charged — remain PENDING.
            if sub["status"] == SubscriptionStatus.PENDING.value:
                conn.execute(
                    "UPDATE subscriptions SET updated_at = ? WHERE id = ?",
                    (now_iso, sub_id),
                )
            return

        if et in {"subscription.activated", "subscription.charged"}:
            start = event.period_start or sub["start_date"] or now_iso
            expiry = event.period_end or default_period_end(
                sub["billing_interval"], now_dt
            ).isoformat()
            next_billing = event.next_billing_date or expiry
            conn.execute(
                """
                UPDATE subscriptions
                SET status = ?, start_date = ?, expiry_date = ?, next_billing_date = ?,
                    grace_period_until = NULL, auto_renew = 1, cancel_at_period_end = 0,
                    updated_at = ?
                WHERE id = ?
                """,
                (SubscriptionStatus.ACTIVE.value, start, expiry, next_billing, now_iso, sub_id),
            )
            return

        if et in {"subscription.pending", "subscription.halted", "payment.failed"}:
            # If user never paid (PENDING), stay PENDING; if renewing, enter PAST_DUE with grace period.
            if sub["status"] == SubscriptionStatus.PENDING.value:
                conn.execute(
                    "UPDATE subscriptions SET updated_at = ? WHERE id = ?",
                    (now_iso, sub_id),
                )
                return
            grace_until = (now_dt + timedelta(days=self._config.grace_period_days)).isoformat()
            conn.execute(
                """
                UPDATE subscriptions
                SET status = ?, grace_period_until = ?, updated_at = ?
                WHERE id = ?
                """,
                (SubscriptionStatus.PAST_DUE.value, grace_until, now_iso, sub_id),
            )
            return

        if et == "subscription.cancelled":
            expiry = event.period_end or sub["expiry_date"]
            conn.execute(
                """
                UPDATE subscriptions
                SET status = ?, auto_renew = 0, cancel_at_period_end = 1,
                    cancelled_at = COALESCE(cancelled_at, ?), next_billing_date = NULL,
                    expiry_date = COALESCE(?, expiry_date), updated_at = ?
                WHERE id = ?
                """,
                (SubscriptionStatus.CANCELLED.value, now_iso, expiry, now_iso, sub_id),
            )
            return

        if et in {"subscription.completed", "subscription.expired"}:
            conn.execute(
                """
                UPDATE subscriptions
                SET status = ?, auto_renew = 0, next_billing_date = NULL,
                    expiry_date = COALESCE(?, ?), updated_at = ?
                WHERE id = ?
                """,
                (SubscriptionStatus.EXPIRED.value, event.period_end, now_iso, now_iso, sub_id),
            )
            return

        if et in {"refund.processed", "payment.dispute.created", "payment.dispute.lost"}:
            conn.execute(
                """
                UPDATE subscriptions
                SET status = ?, auto_renew = 0, next_billing_date = NULL,
                    grace_period_until = NULL, expiry_date = ?, updated_at = ?
                WHERE id = ?
                """,
                (SubscriptionStatus.REFUNDED.value, now_iso, now_iso, sub_id),
            )
