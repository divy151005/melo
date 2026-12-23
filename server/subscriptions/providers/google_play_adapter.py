"""Future Google Play Billing adapter (NOT active yet).

Docs: https://developer.android.com/google/play/billing

Planned integration when MELO ships on Google Play Store:
- Map internal plan IDs to Play Console subscription product IDs:
  - `melo_plus_monthly` -> `melo_plus_monthly` (base plan: `monthly`)
  - `melo_plus_annual` -> `melo_plus_annual` (base plan: `annual`)
- Verify purchase tokens server-side via Google Play Developer API
  (`purchases.subscriptionsv2.get`).
- Acknowledge new purchases within 3 days (`subscriptions.acknowledge`).
- Process Real-time Developer Notifications (RTDN) via Google Cloud Pub/Sub
  for renewals, grace periods, account holds, cancellations, revocations, and refunds.
- Sync into the central `subscriptions` and `payment_transactions` tables using
  the exact same entitlement engine.

IMPORTANT: Google Play digital subscriptions must comply with Play Billing
policies (and any applicable alternative billing programme) before launch.
Do NOT implement fake purchases here.
"""

from __future__ import annotations

from typing import Any

from subscriptions.providers.base import (
    NormalizedWebhookEvent,
    PaymentProviderAdapter,
    PaymentProviderNotConfigured,
    ProviderPaymentSnapshot,
    ProviderSubscriptionCreateResult,
    ProviderSubscriptionSnapshot,
)


class GooglePlayBillingAdapter(PaymentProviderAdapter):
    provider_name = "google_play"

    def _not_ready(self) -> PaymentProviderNotConfigured:
        return PaymentProviderNotConfigured(
            "Google Play Billing is not configured yet. It will be enabled when "
            "MELO is published on the Google Play Store."
        )

    async def create_subscription(self, **kwargs: Any) -> ProviderSubscriptionCreateResult:
        raise self._not_ready()

    def verify_payment_signature(
        self,
        *,
        provider_subscription_id: str,
        provider_payment_id: str,
        signature: str,
    ) -> bool:
        return False

    async def fetch_subscription(
        self, provider_subscription_id: str
    ) -> ProviderSubscriptionSnapshot:
        raise self._not_ready()

    async def fetch_payment(self, provider_payment_id: str) -> ProviderPaymentSnapshot:
        raise self._not_ready()

    async def cancel_subscription(
        self, provider_subscription_id: str, *, cancel_at_cycle_end: bool = True
    ) -> ProviderSubscriptionSnapshot:
        raise self._not_ready()

    def verify_webhook_signature(self, *, raw_body: bytes, signature: str) -> bool:
        return False

    def parse_webhook_event(
        self, *, headers: dict[str, str], payload: dict[str, Any], raw_body: bytes
    ) -> NormalizedWebhookEvent:
        raise self._not_ready()
