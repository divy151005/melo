"""Environment-driven configuration for MELO subscriptions and payment providers.

Prices, plan IDs, grace periods, and provider credentials are read from
environment variables so nothing is hardcoded in the mobile client and live
billing cannot accidentally activate without explicit configuration.
"""

from __future__ import annotations

import os
from dataclasses import dataclass

DEFAULT_BASIC_FEATURES = [
    "Anonymous conversations",
    "Standard matching",
    "Basic AI conversation prompts",
    "Standard conversation sessions",
    "Essential safety features, reporting & blocking",
    "Ability to end conversations anytime",
    "Basic personal reflection",
]

DEFAULT_PLUS_FEATURES = [
    "Advanced matching preferences",
    "Personalised AI reflection journeys",
    "Additional conversation experiences",
    "Premium visual themes",
    "Additional customisation options",
    "Enhanced personalisation",
]


def _int_env(name: str, default: int) -> int:
    try:
        return int(os.getenv(name, str(default)))
    except ValueError:
        return default


def _bool_env(name: str, default: bool = False) -> bool:
    raw = os.getenv(name)
    if raw is None:
        return default
    return raw.strip().lower() in {"1", "true", "yes", "on"}


@dataclass(frozen=True)
class PlanSeed:
    id: str
    name: str
    billing_interval: str  # monthly | annual
    amount_minor: int  # INR paise
    currency: str
    provider: str
    provider_plan_id: str | None
    description: str
    features: list[str]


@dataclass(frozen=True)
class SubscriptionConfig:
    payments_mode: str  # "test" or "live"
    live_approved: bool
    grace_period_days: int
    currency: str
    monthly_amount_minor: int
    annual_amount_minor: int
    razorpay_key_id: str
    razorpay_key_secret: str
    razorpay_webhook_secret: str
    razorpay_plan_id_monthly: str
    razorpay_plan_id_annual: str
    razorpay_management_url: str
    google_play_management_url: str
    apple_management_url: str
    terms_url: str
    privacy_url: str

    @property
    def razorpay_configured(self) -> bool:
        return bool(self.razorpay_key_id and self.razorpay_key_secret)

    @property
    def razorpay_webhook_configured(self) -> bool:
        return bool(self.razorpay_webhook_secret)

    def can_charge_mode(self) -> tuple[bool, str | None]:
        """Guard against accidental live billing before explicit approval."""
        if not self.razorpay_configured:
            return (
                False,
                "Razorpay test credentials are not configured on the server yet.",
            )
        if self.payments_mode == "live":
            if not self.live_approved:
                return (
                    False,
                    "Live billing is locked until MELO_ALLOW_LIVE_PAYMENTS=true is explicitly enabled.",
                )
            if self.razorpay_key_id.startswith("rzp_test_"):
                return (
                    False,
                    "Server is set to live mode but holds a Razorpay test key.",
                )
        else:
            if self.razorpay_key_id.startswith("rzp_live_"):
                return (
                    False,
                    "Server is set to test mode; refusing to use a Razorpay live key.",
                )
        return True, None

    def plan_seeds(self) -> list[PlanSeed]:
        return [
            PlanSeed(
                id="melo_plus_monthly",
                name="MELO Plus Monthly",
                billing_interval="monthly",
                amount_minor=self.monthly_amount_minor,
                currency=self.currency,
                provider="razorpay",
                provider_plan_id=self.razorpay_plan_id_monthly or None,
                description="Flexible monthly renewal. Cancel anytime before the next billing date.",
                features=list(DEFAULT_PLUS_FEATURES),
            ),
            PlanSeed(
                id="melo_plus_annual",
                name="MELO Plus Annual",
                billing_interval="annual",
                amount_minor=self.annual_amount_minor,
                currency=self.currency,
                provider="razorpay",
                provider_plan_id=self.razorpay_plan_id_annual or None,
                description="Billed once a year. Save compared to monthly billing; cancel anytime.",
                features=list(DEFAULT_PLUS_FEATURES),
            ),
        ]


def load_subscription_config() -> SubscriptionConfig:
    mode = os.getenv("MELO_PAYMENTS_MODE", "test").strip().lower()
    if mode not in {"test", "live"}:
        mode = "test"
    return SubscriptionConfig(
        payments_mode=mode,
        live_approved=_bool_env("MELO_ALLOW_LIVE_PAYMENTS", False),
        grace_period_days=max(0, _int_env("SUBSCRIPTION_GRACE_DAYS", 3)),
        currency=os.getenv("MELO_SUBSCRIPTION_CURRENCY", "INR").strip().upper(),
        monthly_amount_minor=_int_env("MELO_PLAN_MONTHLY_AMOUNT_MINOR", 14900),
        annual_amount_minor=_int_env("MELO_PLAN_ANNUAL_AMOUNT_MINOR", 99900),
        razorpay_key_id=os.getenv("RAZORPAY_KEY_ID", "").strip(),
        razorpay_key_secret=os.getenv("RAZORPAY_KEY_SECRET", "").strip(),
        razorpay_webhook_secret=os.getenv("RAZORPAY_WEBHOOK_SECRET", "").strip(),
        razorpay_plan_id_monthly=os.getenv("RAZORPAY_PLAN_ID_MONTHLY", "").strip(),
        razorpay_plan_id_annual=os.getenv("RAZORPAY_PLAN_ID_ANNUAL", "").strip(),
        razorpay_management_url=os.getenv(
            "RAZORPAY_MANAGEMENT_URL", "https://dashboard.razorpay.com/"
        ).strip(),
        google_play_management_url="https://play.google.com/store/account/subscriptions",
        apple_management_url="https://apps.apple.com/account/subscriptions",
        terms_url=os.getenv("MELO_TERMS_URL", "https://github.com/divy151005/melo").strip(),
        privacy_url=os.getenv("MELO_PRIVACY_URL", "https://github.com/divy151005/melo").strip(),
    )
