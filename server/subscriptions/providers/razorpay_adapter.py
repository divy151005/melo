"""Razorpay Subscriptions adapter using the official Razorpay Python SDK.

Docs: https://razorpay.com/docs/payments/subscriptions/
Security invariants:
- `RAZORPAY_KEY_SECRET` and `RAZORPAY_WEBHOOK_SECRET` stay strictly server-side.
- `checkout_payload` only exposes the public `key_id` and `subscription_id`.
- Payment signatures are checked with HMAC-SHA256 (`payment_id|subscription_id`).
- Webhook signatures are checked with HMAC-SHA256 over the exact raw bytes body.
"""

from __future__ import annotations

import asyncio
import hashlib
import hmac
from datetime import datetime, timezone
from typing import Any

import razorpay

from subscriptions.config import SubscriptionConfig
from subscriptions.providers.base import (
    NormalizedWebhookEvent,
    PaymentProviderAdapter,
    PaymentProviderError,
    PaymentProviderNotConfigured,
    ProviderPaymentSnapshot,
    ProviderSubscriptionCreateResult,
    ProviderSubscriptionSnapshot,
)


def _ts_to_iso(ts: int | float | None) -> str | None:
    if not ts:
        return None
    return datetime.fromtimestamp(float(ts), tz=timezone.utc).isoformat()


class RazorpayAdapter(PaymentProviderAdapter):
    provider_name = "razorpay"

    def __init__(self, config: SubscriptionConfig, client: Any | None = None) -> None:
        self._config = config
        self._client = client

    def _ensure_client(self) -> Any:
        if self._client is not None:
            return self._client
        ok, reason = self._config.can_charge_mode()
        if not ok:
            raise PaymentProviderNotConfigured(reason or "Razorpay is not configured.")
        self._client = razorpay.Client(
            auth=(self._config.razorpay_key_id, self._config.razorpay_key_secret)
        )
        return self._client

    async def create_subscription(
        self,
        *,
        user_id: str,
        user_email: str,
        plan_id: str,
        provider_plan_id: str,
        billing_interval: str,
        amount_minor: int,
        currency: str,
        plan_name: str,
    ) -> ProviderSubscriptionCreateResult:
        if not provider_plan_id:
            raise PaymentProviderNotConfigured(
                f"Razorpay plan ID is not configured for {plan_id}. "
                "Create the plan in the Razorpay Dashboard and set its env var."
            )
        client = self._ensure_client()
        # Razorpay requires `total_count` for subscriptions (e.g. 120 monthly cycles or 10 annual cycles).
        total_count = 10 if billing_interval == "annual" else 120
        payload = {
            "plan_id": provider_plan_id,
            "total_count": total_count,
            "quantity": 1,
            "customer_notify": 1,
            "notes": {
                "melo_user_id": user_id,
                "melo_plan_id": plan_id,
            },
        }
        try:
            res = await asyncio.to_thread(client.subscription.create, payload)
        except PaymentProviderError:
            raise
        except Exception as exc:
            raise PaymentProviderError(f"Razorpay subscription creation failed: {exc}") from exc

        sub_id = str(res.get("id") or "")
        if not sub_id:
            raise PaymentProviderError("Razorpay did not return a subscription ID.")

        checkout_payload = {
            "key": self._config.razorpay_key_id,  # public key only — never secret
            "subscription_id": sub_id,
            "name": "MELO",
            "description": plan_name,
            "prefill": {"email": user_email},
            "theme": {"color": "#7C5CE8"},
            "notes": {
                "melo_plan_id": plan_id,
            },
        }
        return ProviderSubscriptionCreateResult(
            provider_subscription_id=sub_id,
            status=str(res.get("status") or "created"),
            checkout_payload=checkout_payload,
        )

    def verify_payment_signature(
        self,
        *,
        provider_subscription_id: str,
        provider_payment_id: str,
        signature: str,
    ) -> bool:
        secret = self._config.razorpay_key_secret
        if not secret or not provider_subscription_id or not provider_payment_id or not signature:
            return False
        message = f"{provider_payment_id}|{provider_subscription_id}".encode("utf-8")
        expected = hmac.new(secret.encode("utf-8"), message, hashlib.sha256).hexdigest()
        return hmac.compare_digest(expected, signature.strip())

    async def fetch_subscription(
        self, provider_subscription_id: str
    ) -> ProviderSubscriptionSnapshot:
        client = self._ensure_client()
        try:
            res = await asyncio.to_thread(client.subscription.fetch, provider_subscription_id)
        except Exception as exc:
            raise PaymentProviderError(f"Razorpay subscription fetch failed: {exc}") from exc

        raw_status = str(res.get("status") or "").lower()
        return ProviderSubscriptionSnapshot(
            provider_subscription_id=str(res.get("id") or provider_subscription_id),
            raw_status=raw_status,
            current_start=_ts_to_iso(res.get("current_start") or res.get("start_at")),
            current_end=_ts_to_iso(res.get("current_end") or res.get("end_at")),
            charge_at=_ts_to_iso(res.get("charge_at")),
            auto_renew=raw_status not in {"cancelled", "completed", "expired"},
            raw_payload=res,
        )

    async def fetch_payment(self, provider_payment_id: str) -> ProviderPaymentSnapshot:
        client = self._ensure_client()
        try:
            res = await asyncio.to_thread(client.payment.fetch, provider_payment_id)
        except Exception as exc:
            raise PaymentProviderError(f"Razorpay payment fetch failed: {exc}") from exc

        return ProviderPaymentSnapshot(
            provider_payment_id=str(res.get("id") or provider_payment_id),
            provider_subscription_id=res.get("subscription_id"),
            status=str(res.get("status") or "").lower(),
            amount_minor=int(res.get("amount") or 0),
            currency=str(res.get("currency") or "INR").upper(),
            order_id=res.get("order_id"),
            paid_at=_ts_to_iso(res.get("created_at")),
        )

    async def cancel_subscription(
        self, provider_subscription_id: str, *, cancel_at_cycle_end: bool = True
    ) -> ProviderSubscriptionSnapshot:
        client = self._ensure_client()
        options = {"cancel_at_cycle_end": 1 if cancel_at_cycle_end else 0}
        try:
            res = await asyncio.to_thread(
                client.subscription.cancel, provider_subscription_id, options
            )
        except Exception as exc:
            raise PaymentProviderError(f"Razorpay subscription cancellation failed: {exc}") from exc

        return ProviderSubscriptionSnapshot(
            provider_subscription_id=str(res.get("id") or provider_subscription_id),
            raw_status=str(res.get("status") or "cancelled").lower(),
            current_start=_ts_to_iso(res.get("current_start")),
            current_end=_ts_to_iso(res.get("current_end") or res.get("end_at")),
            charge_at=None,
            auto_renew=False,
            raw_payload=res,
        )

    def verify_webhook_signature(self, *, raw_body: bytes, signature: str) -> bool:
        secret = self._config.razorpay_webhook_secret
        if not secret or not signature:
            return False
        expected = hmac.new(secret.encode("utf-8"), raw_body, hashlib.sha256).hexdigest()
        return hmac.compare_digest(expected, signature.strip())

    def parse_webhook_event(
        self, *, headers: dict[str, str], payload: dict[str, Any], raw_body: bytes
    ) -> NormalizedWebhookEvent:
        event_type = str(payload.get("event") or "unknown")
        # Prefer Razorpay's official unique event header; fall back to body hash for idempotency.
        event_id = (
            headers.get("x-razorpay-event-id")
            or headers.get("X-Razorpay-Event-Id")
            or f"sha256:{hashlib.sha256(raw_body).hexdigest()}"
        )
        pl = payload.get("payload") or {}
        sub_entity = ((pl.get("subscription") or {}).get("entity")) or {}
        pay_entity = ((pl.get("payment") or {}).get("entity")) or {}
        refund_entity = ((pl.get("refund") or {}).get("entity")) or {}
        dispute_entity = ((pl.get("dispute") or {}).get("entity")) or {}

        sub_id = sub_entity.get("id") or pay_entity.get("subscription_id")
        payment_id = (
            pay_entity.get("id")
            or refund_entity.get("payment_id")
            or dispute_entity.get("payment_id")
        )
        amount_minor = (
            refund_entity.get("amount")
            if refund_entity.get("amount") is not None
            else (
                dispute_entity.get("amount")
                if dispute_entity.get("amount") is not None
                else pay_entity.get("amount")
            )
        )
        currency = (
            refund_entity.get("currency")
            or dispute_entity.get("currency")
            or pay_entity.get("currency")
            or "INR"
        )

        return NormalizedWebhookEvent(
            provider=self.provider_name,
            event_id=str(event_id),
            event_type=event_type,
            provider_subscription_id=str(sub_id) if sub_id else None,
            provider_payment_id=str(payment_id) if payment_id else None,
            provider_order_id=pay_entity.get("order_id"),
            amount_minor=int(amount_minor) if amount_minor is not None else None,
            currency=str(currency).upper(),
            payment_status=pay_entity.get("status") or refund_entity.get("status"),
            period_start=_ts_to_iso(sub_entity.get("current_start")),
            period_end=_ts_to_iso(sub_entity.get("current_end") or sub_entity.get("end_at")),
            next_billing_date=_ts_to_iso(sub_entity.get("charge_at")),
            raw_event=payload,
        )
