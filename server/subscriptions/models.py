"""Enums and Pydantic API models for MELO subscriptions."""

from __future__ import annotations

from enum import Enum
from typing import Any

from pydantic import BaseModel, Field


class SubscriptionStatus(str, Enum):
    FREE = "FREE"
    PENDING = "PENDING"
    ACTIVE = "ACTIVE"
    PAST_DUE = "PAST_DUE"
    CANCELLED = "CANCELLED"
    EXPIRED = "EXPIRED"
    REFUNDED = "REFUNDED"


class PaymentProvider(str, Enum):
    RAZORPAY = "razorpay"
    GOOGLE_PLAY = "google_play"
    APPLE_APP_STORE = "apple_app_store"


class BillingInterval(str, Enum):
    MONTHLY = "monthly"
    ANNUAL = "annual"


class SubscriptionPlanResponse(BaseModel):
    id: str
    name: str
    tier: str
    billing_interval: BillingInterval
    amount_minor: int
    display_price: str
    currency: str
    billing_period_label: str
    renewal_terms: str
    description: str
    features: list[str]
    provider: PaymentProvider
    available_for_checkout: bool


class PlansListResponse(BaseModel):
    basic_features: list[str]
    plus_features: list[str]
    safety_always_free_note: str
    payments_mode: str
    razorpay_configured: bool
    terms_url: str
    privacy_url: str
    plans: list[SubscriptionPlanResponse]


class CreateSubscriptionRequest(BaseModel):
    plan_id: str = Field(..., min_length=3, max_length=64)
    provider: PaymentProvider = PaymentProvider.RAZORPAY


class CreateSubscriptionResponse(BaseModel):
    subscription_id: str
    provider: PaymentProvider
    provider_subscription_id: str
    status: SubscriptionStatus
    plan_id: str
    plan_name: str
    amount_minor: int
    display_price: str
    currency: str
    billing_interval: BillingInterval
    payments_mode: str
    # Public checkout config (NEVER includes Key Secret).
    checkout_payload: dict[str, Any]


class VerifyPaymentRequest(BaseModel):
    provider: PaymentProvider = PaymentProvider.RAZORPAY
    provider_subscription_id: str = Field(..., min_length=3, max_length=128)
    provider_payment_id: str = Field(..., min_length=3, max_length=128)
    signature: str = Field(..., min_length=8, max_length=512)


class CancelSubscriptionRequest(BaseModel):
    cancel_at_cycle_end: bool = True


class EntitlementResponse(BaseModel):
    tier: str  # "MELO Basic" | "MELO Plus"
    is_premium: bool
    status: SubscriptionStatus
    display_status: str
    plan_id: str | None = None
    plan_name: str | None = None
    billing_interval: BillingInterval | None = None
    provider: PaymentProvider | None = None
    provider_subscription_id: str | None = None
    start_date: str | None = None
    expiry_date: str | None = None
    next_billing_date: str | None = None
    grace_period_until: str | None = None
    auto_renew: bool = False
    cancel_at_period_end: bool = False
    cancelled_at: str | None = None
    management_url: str | None = None
    unlocked_features: list[str]
    can_cancel: bool = False
    last_checked_at: str


class TransactionItem(BaseModel):
    id: str
    subscription_id: str | None = None
    provider: PaymentProvider
    provider_payment_id: str
    amount_minor: int
    display_amount: str
    currency: str
    status: str
    event_type: str | None = None
    payment_date: str


class TransactionsResponse(BaseModel):
    transactions: list[TransactionItem]


def format_amount(amount_minor: int, currency: str) -> str:
    whole = amount_minor / 100
    if currency.upper() == "INR":
        if amount_minor % 100 == 0:
            return f"₹{int(whole)}"
        return f"₹{whole:.2f}"
    if amount_minor % 100 == 0:
        return f"{currency.upper()} {int(whole)}"
    return f"{currency.upper()} {whole:.2f}"
