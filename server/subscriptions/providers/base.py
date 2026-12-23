"""Provider-independent adapter interface for subscription billing."""

from __future__ import annotations

from abc import ABC, abstractmethod
from dataclasses import dataclass, field
from typing import Any


@dataclass(frozen=True)
class ProviderSubscriptionCreateResult:
    provider_subscription_id: str
    status: str
    checkout_payload: dict[str, Any] = field(default_factory=dict)


@dataclass(frozen=True)
class ProviderSubscriptionSnapshot:
    provider_subscription_id: str
    raw_status: str
    current_start: str | None = None
    current_end: str | None = None
    charge_at: str | None = None
    auto_renew: bool = True
    raw_payload: dict[str, Any] = field(default_factory=dict)


@dataclass(frozen=True)
class ProviderPaymentSnapshot:
    provider_payment_id: str
    provider_subscription_id: str | None
    status: str
    amount_minor: int
    currency: str
    order_id: str | None = None
    paid_at: str | None = None


@dataclass(frozen=True)
class NormalizedWebhookEvent:
    provider: str
    event_id: str
    event_type: str
    provider_subscription_id: str | None = None
    provider_payment_id: str | None = None
    provider_order_id: str | None = None
    amount_minor: int | None = None
    currency: str | None = None
    payment_status: str | None = None
    period_start: str | None = None
    period_end: str | None = None
    next_billing_date: str | None = None
    raw_event: dict[str, Any] = field(default_factory=dict)


class PaymentProviderError(Exception):
    """Raised when a payment provider call or verification fails."""


class PaymentProviderNotConfigured(PaymentProviderError):
    """Raised when a provider is missing credentials or not yet implemented."""


class PaymentProviderAdapter(ABC):
    provider_name: str

    @abstractmethod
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
        """Create a subscription at the external billing provider."""

    @abstractmethod
    def verify_payment_signature(
        self,
        *,
        provider_subscription_id: str,
        provider_payment_id: str,
        signature: str,
    ) -> bool:
        """Cryptographically verify the client-returned payment proof."""

    @abstractmethod
    async def fetch_subscription(
        self, provider_subscription_id: str
    ) -> ProviderSubscriptionSnapshot:
        """Fetch the authoritative subscription status from the provider."""

    @abstractmethod
    async def fetch_payment(self, provider_payment_id: str) -> ProviderPaymentSnapshot:
        """Fetch the authoritative payment status from the provider."""

    @abstractmethod
    async def cancel_subscription(
        self, provider_subscription_id: str, *, cancel_at_cycle_end: bool = True
    ) -> ProviderSubscriptionSnapshot:
        """Cancel automatic renewal for a subscription at the provider."""

    @abstractmethod
    def verify_webhook_signature(self, *, raw_body: bytes, signature: str) -> bool:
        """Verify webhook authenticity against the exact raw request body."""

    @abstractmethod
    def parse_webhook_event(
        self, *, headers: dict[str, str], payload: dict[str, Any], raw_body: bytes
    ) -> NormalizedWebhookEvent:
        """Normalize provider webhook payloads into a common internal event."""
