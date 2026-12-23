"""Future Apple App Store / StoreKit 2 adapter (NOT active yet).

Docs: https://developer.apple.com/in-app-purchase/

Planned integration when MELO ships on iOS:
- Auto-renewable subscription products:
  - `melo_plus_monthly`
  - `melo_plus_annual`
- Verify signed JWS transactions server-side using the App Store Server API
  and Apple root certificate chain.
- Receive and verify App Store Server Notifications v2 (`SUBSCRIBED`,
  `DID_RENEW`, `DID_FAIL_TO_RENEW`, `GRACE_PERIOD_EXPIRED`, `DID_CHANGE_RENEWAL_STATUS`,
  `EXPIRED`, `REFUND`, `REVOKE`).
- Restore purchases across Apple devices and sync into the central MELO
  entitlement database.

IMPORTANT: Never bypass Apple In-App Purchase requirements on iOS and never
implement fake purchase confirmations here.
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


class AppleStoreKitAdapter(PaymentProviderAdapter):
    provider_name = "apple_app_store"

    def _not_ready(self) -> PaymentProviderNotConfigured:
        return PaymentProviderNotConfigured(
            "Apple App Store / StoreKit billing is not configured yet. It will be "
            "enabled when MELO is published on the iOS App Store."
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
