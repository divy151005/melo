"""Comprehensive automated tests for MELO subscriptions, auth, entitlements, and webhooks.

All tests use isolated temporary SQLite databases, Razorpay test-mode dummy
credentials, and mock provider adapters — zero real payment credentials.
"""

from __future__ import annotations

import hashlib
import hmac
import json
import os
import sqlite3
from datetime import timedelta
from pathlib import Path
from typing import Any

import pytest
from fastapi.testclient import TestClient

# Ensure test environment variables are configured BEFORE importing main/app.
os.environ["MELO_JWT_SECRET"] = "test-jwt-secret-key-do-not-use-in-production-1234567890"
os.environ["MELO_PAYMENTS_MODE"] = "test"
os.environ["MELO_ALLOW_LIVE_PAYMENTS"] = "false"
os.environ["MELO_DISCONNECT_GRACE_SECONDS"] = "0"

from db import db_connection, db_transaction, init_db, utc_now, utc_now_iso
from main import app
from rate_limit import rate_limiter
from subscriptions.config import SubscriptionConfig
from subscriptions.providers.base import (
    PaymentProviderAdapter,
    PaymentProviderError,
    ProviderPaymentSnapshot,
    ProviderSubscriptionCreateResult,
    ProviderSubscriptionSnapshot,
)
from subscriptions.providers.razorpay_adapter import RazorpayAdapter
from subscriptions.router import set_subscription_service
from subscriptions.service import SubscriptionService

TEST_KEY_ID = "rzp_test_dummykeyid123"
TEST_KEY_SECRET = "dummy_key_secret_for_tests_only"
TEST_WEBHOOK_SECRET = "dummy_webhook_secret_for_tests_only"


def _make_config() -> SubscriptionConfig:
    return SubscriptionConfig(
        payments_mode="test",
        live_approved=False,
        grace_period_days=3,
        currency="INR",
        monthly_amount_minor=14900,
        annual_amount_minor=99900,
        razorpay_key_id=TEST_KEY_ID,
        razorpay_key_secret=TEST_KEY_SECRET,
        razorpay_webhook_secret=TEST_WEBHOOK_SECRET,
        razorpay_plan_id_monthly="plan_test_monthly",
        razorpay_plan_id_annual="plan_test_annual",
        razorpay_management_url="https://dashboard.razorpay.com/",
        google_play_management_url="https://play.google.com/store/account/subscriptions",
        apple_management_url="https://apps.apple.com/account/subscriptions",
        terms_url="https://example.com/terms",
        privacy_url="https://example.com/privacy",
    )


def _sign_payment(payment_id: str, subscription_id: str) -> str:
    msg = f"{payment_id}|{subscription_id}".encode("utf-8")
    return hmac.new(TEST_KEY_SECRET.encode("utf-8"), msg, hashlib.sha256).hexdigest()


def _sign_webhook(raw_body: bytes) -> str:
    return hmac.new(TEST_WEBHOOK_SECRET.encode("utf-8"), raw_body, hashlib.sha256).hexdigest()


class FakeRazorpayAdapter(PaymentProviderAdapter):
    """Wraps real Razorpay HMAC & webhook parsing with controllable API snapshots."""

    provider_name = "razorpay"

    def __init__(self, config: SubscriptionConfig) -> None:
        self._real = RazorpayAdapter(config)
        self._config = config
        self._counter = 0
        self.subscriptions: dict[str, ProviderSubscriptionSnapshot] = {}
        self.payments: dict[str, ProviderPaymentSnapshot] = {}
        self.fail_create = False
        self.fail_fetch = False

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
        if self.fail_create:
            raise PaymentProviderError("Simulated provider outage")
        self._counter += 1
        sub_id = f"sub_test_{self._counter}"
        now = utc_now()
        days = 365 if billing_interval == "annual" else 30
        self.subscriptions[sub_id] = ProviderSubscriptionSnapshot(
            provider_subscription_id=sub_id,
            raw_status="active",
            current_start=now.isoformat(),
            current_end=(now + timedelta(days=days)).isoformat(),
            charge_at=(now + timedelta(days=days)).isoformat(),
            auto_renew=True,
        )
        return ProviderSubscriptionCreateResult(
            provider_subscription_id=sub_id,
            status="created",
            checkout_payload={
                "key": self._config.razorpay_key_id,
                "subscription_id": sub_id,
                "name": "MELO",
                "description": plan_name,
                "prefill": {"email": user_email},
                "theme": {"color": "#7C5CE8"},
            },
        )

    def verify_payment_signature(
        self,
        *,
        provider_subscription_id: str,
        provider_payment_id: str,
        signature: str,
    ) -> bool:
        return self._real.verify_payment_signature(
            provider_subscription_id=provider_subscription_id,
            provider_payment_id=provider_payment_id,
            signature=signature,
        )

    async def fetch_subscription(
        self, provider_subscription_id: str
    ) -> ProviderSubscriptionSnapshot:
        if self.fail_fetch:
            raise PaymentProviderError("Simulated network interruption")
        if provider_subscription_id not in self.subscriptions:
            raise PaymentProviderError("Unknown subscription")
        return self.subscriptions[provider_subscription_id]

    async def fetch_payment(self, provider_payment_id: str) -> ProviderPaymentSnapshot:
        if self.fail_fetch:
            raise PaymentProviderError("Simulated network interruption")
        if provider_payment_id not in self.payments:
            return ProviderPaymentSnapshot(
                provider_payment_id=provider_payment_id,
                provider_subscription_id=None,
                status="captured",
                amount_minor=14900,
                currency="INR",
                paid_at=utc_now_iso(),
            )
        return self.payments[provider_payment_id]

    async def cancel_subscription(
        self, provider_subscription_id: str, *, cancel_at_cycle_end: bool = True
    ) -> ProviderSubscriptionSnapshot:
        existing = self.subscriptions[provider_subscription_id]
        updated = ProviderSubscriptionSnapshot(
            provider_subscription_id=provider_subscription_id,
            raw_status="cancelled",
            current_start=existing.current_start,
            current_end=existing.current_end,
            charge_at=None,
            auto_renew=False,
        )
        self.subscriptions[provider_subscription_id] = updated
        return updated

    def verify_webhook_signature(self, *, raw_body: bytes, signature: str) -> bool:
        return self._real.verify_webhook_signature(raw_body=raw_body, signature=signature)

    def parse_webhook_event(
        self, *, headers: dict[str, str], payload: dict[str, Any], raw_body: bytes
    ):
        return self._real.parse_webhook_event(
            headers=headers, payload=payload, raw_body=raw_body
        )


@pytest.fixture()
def env(tmp_path: Path):
    db_file = str(tmp_path / "melo_test.db")
    os.environ["MELO_DB_PATH"] = db_file
    rate_limiter.reset()
    init_db(db_file)
    cfg = _make_config()
    fake = FakeRazorpayAdapter(cfg)
    from subscriptions.models import PaymentProvider

    service = SubscriptionService(
        config=cfg,
        adapters={
            PaymentProvider.RAZORPAY: fake,
        },
    )
    service.seed_plans()
    set_subscription_service(service)
    client = TestClient(app)
    yield client, fake, cfg, db_file
    set_subscription_service(None)


def _register(client: TestClient, email: str, password: str = "SafePass123!") -> tuple[str, dict]:
    resp = client.post("/api/auth/register", json={"email": email, "password": password})
    assert resp.status_code == 201, resp.text
    data = resp.json()
    return data["access_token"], data["user"]


def _auth_header(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


def _send_webhook(
    client: TestClient,
    event_id: str,
    event_type: str,
    payload_body: dict[str, Any],
    *,
    signature_override: str | None = None,
):
    raw = json.dumps({"event": event_type, "payload": payload_body}).encode("utf-8")
    sig = signature_override if signature_override is not None else _sign_webhook(raw)
    return client.post(
        "/api/webhooks/razorpay",
        content=raw,
        headers={
            "Content-Type": "application/json",
            "X-Razorpay-Signature": sig,
            "X-Razorpay-Event-Id": event_id,
        },
    )


def _activate_plan(
    client: TestClient, fake: FakeRazorpayAdapter, token: str, plan_id: str, payment_id: str
) -> tuple[str, dict]:
    create_resp = client.post(
        "/api/subscriptions/create",
        headers=_auth_header(token),
        json={"plan_id": plan_id, "provider": "razorpay"},
    )
    assert create_resp.status_code == 200, create_resp.text
    created = create_resp.json()
    # Secret must never appear in API payload
    assert TEST_KEY_SECRET not in json.dumps(created)
    assert TEST_WEBHOOK_SECRET not in json.dumps(created)

    sub_id = created["provider_subscription_id"]
    fake.payments[payment_id] = ProviderPaymentSnapshot(
        provider_payment_id=payment_id,
        provider_subscription_id=sub_id,
        status="captured",
        amount_minor=created["amount_minor"],
        currency="INR",
        paid_at=utc_now_iso(),
    )
    verify_resp = client.post(
        "/api/subscriptions/verify",
        headers=_auth_header(token),
        json={
            "provider": "razorpay",
            "provider_subscription_id": sub_id,
            "provider_payment_id": payment_id,
            "signature": _sign_payment(payment_id, sub_id),
        },
    )
    assert verify_resp.status_code == 200, verify_resp.text
    return sub_id, verify_resp.json()


def test_plans_endpoint_and_safety_always_free(env) -> None:
    client, _, _, _ = env
    resp = client.get("/api/subscriptions/plans")
    assert resp.status_code == 200
    data = resp.json()
    assert data["payments_mode"] == "test"
    assert data["razorpay_configured"] is True
    assert "always free" in data["safety_always_free_note"].lower()
    ids = [p["id"] for p in data["plans"]]
    assert ids == ["melo_plus_monthly", "melo_plus_annual"]
    assert data["plans"][0]["display_price"] == "₹149"
    assert data["plans"][1]["display_price"] == "₹999"


def test_successful_monthly_subscription(env) -> None:
    client, fake, _, _ = env
    token, _ = _register(client, "monthly@example.com")
    sub_id, ent = _activate_plan(client, fake, token, "melo_plus_monthly", "pay_m_1")
    assert ent["is_premium"] is True
    assert ent["status"] == "ACTIVE"
    assert ent["plan_id"] == "melo_plus_monthly"
    assert ent["provider_subscription_id"] == sub_id

    txs = client.get("/api/subscriptions/transactions", headers=_auth_header(token)).json()
    assert len(txs["transactions"]) == 1
    assert txs["transactions"][0]["display_amount"] == "₹149"


def test_successful_annual_subscription(env) -> None:
    client, fake, _, _ = env
    token, _ = _register(client, "annual@example.com")
    _, ent = _activate_plan(client, fake, token, "melo_plus_annual", "pay_a_1")
    assert ent["is_premium"] is True
    assert ent["status"] == "ACTIVE"
    assert ent["plan_id"] == "melo_plus_annual"
    assert ent["billing_interval"] == "annual"


def test_user_closes_checkout_remains_pending_not_premium(env) -> None:
    client, _, _, _ = env
    token, _ = _register(client, "closed@example.com")
    create_resp = client.post(
        "/api/subscriptions/create",
        headers=_auth_header(token),
        json={"plan_id": "melo_plus_monthly", "provider": "razorpay"},
    )
    assert create_resp.status_code == 200
    # User closes checkout without paying.
    me = client.get("/api/subscriptions/me", headers=_auth_header(token)).json()
    assert me["status"] == "PENDING"
    assert me["is_premium"] is False
    assert me["tier"] == "MELO Basic"


def test_payment_failure_does_not_unlock(env) -> None:
    client, fake, _, _ = env
    token, _ = _register(client, "fail@example.com")
    created = client.post(
        "/api/subscriptions/create",
        headers=_auth_header(token),
        json={"plan_id": "melo_plus_monthly", "provider": "razorpay"},
    ).json()
    sub_id = created["provider_subscription_id"]
    fake.payments["pay_fail_1"] = ProviderPaymentSnapshot(
        provider_payment_id="pay_fail_1",
        provider_subscription_id=sub_id,
        status="failed",
        amount_minor=14900,
        currency="INR",
    )
    resp = client.post(
        "/api/subscriptions/verify",
        headers=_auth_header(token),
        json={
            "provider": "razorpay",
            "provider_subscription_id": sub_id,
            "provider_payment_id": "pay_fail_1",
            "signature": _sign_payment("pay_fail_1", sub_id),
        },
    )
    assert resp.status_code == 200
    assert resp.json()["is_premium"] is False
    assert resp.json()["status"] == "PENDING"


def test_invalid_payment_signature_rejected(env) -> None:
    client, _, _, _ = env
    token, _ = _register(client, "badsig@example.com")
    created = client.post(
        "/api/subscriptions/create",
        headers=_auth_header(token),
        json={"plan_id": "melo_plus_monthly", "provider": "razorpay"},
    ).json()
    sub_id = created["provider_subscription_id"]
    resp = client.post(
        "/api/subscriptions/verify",
        headers=_auth_header(token),
        json={
            "provider": "razorpay",
            "provider_subscription_id": sub_id,
            "provider_payment_id": "pay_tampered",
            "signature": "0" * 64,
        },
    )
    assert resp.status_code == 400
    me = client.get("/api/subscriptions/me", headers=_auth_header(token)).json()
    assert me["is_premium"] is False


def test_invalid_and_duplicate_webhooks(env) -> None:
    client, fake, _, _ = env
    token, _ = _register(client, "webhook@example.com")
    sub_id, _ = _activate_plan(client, fake, token, "melo_plus_monthly", "pay_wh_1")

    # Invalid signature rejected.
    bad = _send_webhook(
        client,
        "evt_bad_1",
        "subscription.charged",
        {"subscription": {"entity": {"id": sub_id}}},
        signature_override="bad_signature",
    )
    assert bad.status_code == 400

    # Valid renewal webhook succeeds.
    future_end = int((utc_now() + timedelta(days=60)).timestamp())
    body = {
        "subscription": {"entity": {"id": sub_id, "current_end": future_end, "charge_at": future_end}},
        "payment": {"entity": {"id": "pay_wh_renew_1", "subscription_id": sub_id, "amount": 14900, "currency": "INR"}},
    }
    first = _send_webhook(client, "evt_dup_1", "subscription.charged", body)
    assert first.status_code == 200
    assert first.json()["processed"] is True

    # Duplicate event ID is ignored cleanly with no duplicate transactions.
    dup = _send_webhook(client, "evt_dup_1", "subscription.charged", body)
    assert dup.status_code == 200
    assert dup.json()["duplicate"] is True

    txs = client.get("/api/subscriptions/transactions", headers=_auth_header(token)).json()
    pay_ids = [t["provider_payment_id"] for t in txs["transactions"]]
    assert pay_ids.count("pay_wh_renew_1") == 1


def test_renewal_failure_grace_period_and_recovery(env) -> None:
    client, fake, _, _ = env
    token, _ = _register(client, "grace@example.com")
    sub_id, _ = _activate_plan(client, fake, token, "melo_plus_monthly", "pay_g_1")

    fail = _send_webhook(
        client,
        "evt_fail_1",
        "payment.failed",
        {
            "subscription": {"entity": {"id": sub_id}},
            "payment": {"entity": {"id": "pay_g_fail", "subscription_id": sub_id, "amount": 14900, "currency": "INR"}},
        },
    )
    assert fail.status_code == 200
    me = client.get("/api/subscriptions/me", headers=_auth_header(token)).json()
    assert me["status"] == "PAST_DUE"
    assert me["is_premium"] is True  # inside grace period
    assert me["grace_period_until"] is not None

    # Successful retry restores ACTIVE status.
    future_end = int((utc_now() + timedelta(days=30)).timestamp())
    rec = _send_webhook(
        client,
        "evt_recover_1",
        "subscription.charged",
        {
            "subscription": {"entity": {"id": sub_id, "current_end": future_end, "charge_at": future_end}},
            "payment": {"entity": {"id": "pay_g_ok", "subscription_id": sub_id, "amount": 14900, "currency": "INR"}},
        },
    )
    assert rec.status_code == 200
    me_after = client.get("/api/subscriptions/me", headers=_auth_header(token)).json()
    assert me_after["status"] == "ACTIVE"
    assert me_after["is_premium"] is True


def test_cancel_keeps_access_until_expiry_then_expires(env) -> None:
    client, fake, _, _ = env
    token, _ = _register(client, "cancel@example.com")
    sub_id, _ = _activate_plan(client, fake, token, "melo_plus_monthly", "pay_c_1")

    cancel_resp = client.post(
        "/api/subscriptions/cancel",
        headers=_auth_header(token),
        json={"cancel_at_cycle_end": True},
    )
    assert cancel_resp.status_code == 200
    cancelled = cancel_resp.json()
    assert cancelled["status"] == "CANCELLED"
    assert cancelled["auto_renew"] is False
    # Paid period hasn't ended yet, so access continues.
    assert cancelled["is_premium"] is True

    # Once expiry passes, entitlement drops back to MELO Basic.
    past = (utc_now() - timedelta(minutes=5)).isoformat()
    with db_connection() as conn:
        with db_transaction(conn):
            conn.execute(
                "UPDATE subscriptions SET expiry_date = ? WHERE provider_subscription_id = ?",
                (past, sub_id),
            )
    after = client.get("/api/subscriptions/me", headers=_auth_header(token)).json()
    assert after["status"] == "EXPIRED"
    assert after["is_premium"] is False
    assert after["tier"] == "MELO Basic"


def test_refund_revokes_access(env) -> None:
    client, fake, _, _ = env
    token, _ = _register(client, "refund@example.com")
    sub_id, _ = _activate_plan(client, fake, token, "melo_plus_monthly", "pay_ref_1")

    resp = _send_webhook(
        client,
        "evt_refund_1",
        "refund.processed",
        {
            "subscription": {"entity": {"id": sub_id}},
            "refund": {"entity": {"payment_id": "pay_ref_1", "amount": 14900, "currency": "INR", "status": "processed"}},
        },
    )
    assert resp.status_code == 200
    me = client.get("/api/subscriptions/me", headers=_auth_header(token)).json()
    assert me["status"] == "REFUNDED"
    assert me["is_premium"] is False


def test_unauthenticated_and_cross_user_isolation(env) -> None:
    client, fake, _, _ = env
    # Unauthenticated calls fail with 401.
    assert (
        client.post(
            "/api/subscriptions/create",
            json={"plan_id": "melo_plus_monthly", "provider": "razorpay"},
        ).status_code
        == 401
    )
    assert client.get("/api/subscriptions/me").status_code == 401

    token_a, _ = _register(client, "usera@example.com")
    token_b, _ = _register(client, "userb@example.com")
    sub_a, _ = _activate_plan(client, fake, token_a, "melo_plus_monthly", "pay_iso_a")

    # User B cannot verify/claim User A's subscription.
    hijack = client.post(
        "/api/subscriptions/verify",
        headers=_auth_header(token_b),
        json={
            "provider": "razorpay",
            "provider_subscription_id": sub_a,
            "provider_payment_id": "pay_iso_a",
            "signature": _sign_payment("pay_iso_a", sub_a),
        },
    )
    assert hijack.status_code == 404
    assert client.get("/api/subscriptions/me", headers=_auth_header(token_b)).json()["is_premium"] is False
    assert client.get("/api/subscriptions/transactions", headers=_auth_header(token_b)).json()["transactions"] == []


def test_reinstall_new_device_and_backend_restart_persistence(env) -> None:
    client, fake, cfg, db_file = env
    token1, _ = _register(client, "restore@example.com")
    _activate_plan(client, fake, token1, "melo_plus_annual", "pay_res_1")

    # Simulate backend restart: fresh SubscriptionService backed by the same SQLite DB.
    from subscriptions.models import PaymentProvider

    restarted_service = SubscriptionService(config=cfg, adapters={PaymentProvider.RAZORPAY: fake})
    set_subscription_service(restarted_service)

    # Simulate reinstall / second device: log in fresh and restore entitlement.
    login_resp = client.post(
        "/api/auth/login",
        json={"email": "restore@example.com", "password": "SafePass123!"},
    )
    assert login_resp.status_code == 200
    token2 = login_resp.json()["access_token"]
    restored = client.post("/api/subscriptions/restore", headers=_auth_header(token2)).json()
    assert restored["is_premium"] is True
    assert restored["plan_id"] == "melo_plus_annual"
    assert Path(db_file).exists()


def test_network_disconnect_during_verification_does_not_corrupt(env) -> None:
    client, fake, _, _ = env
    token, _ = _register(client, "netdrop@example.com")
    created = client.post(
        "/api/subscriptions/create",
        headers=_auth_header(token),
        json={"plan_id": "melo_plus_monthly", "provider": "razorpay"},
    ).json()
    sub_id = created["provider_subscription_id"]

    # Provider unreachable during verify -> 502, stays PENDING.
    fake.fail_fetch = True
    resp = client.post(
        "/api/subscriptions/verify",
        headers=_auth_header(token),
        json={
            "provider": "razorpay",
            "provider_subscription_id": sub_id,
            "provider_payment_id": "pay_drop_1",
            "signature": _sign_payment("pay_drop_1", sub_id),
        },
    )
    assert resp.status_code == 502
    assert client.get("/api/subscriptions/me", headers=_auth_header(token)).json()["status"] == "PENDING"

    # Once network recovers, retry succeeds cleanly.
    fake.fail_fetch = False
    retry = client.post(
        "/api/subscriptions/verify",
        headers=_auth_header(token),
        json={
            "provider": "razorpay",
            "provider_subscription_id": sub_id,
            "provider_payment_id": "pay_drop_1",
            "signature": _sign_payment("pay_drop_1", sub_id),
        },
    )
    assert retry.status_code == 200
    assert retry.json()["is_premium"] is True


def test_future_adapters_refuse_fake_purchases(env) -> None:
    client, _, cfg, _ = env
    # Restore default adapter map including Google Play & Apple stubs.
    set_subscription_service(SubscriptionService(config=cfg))
    token, _ = _register(client, "stores@example.com")

    for provider in ("google_play", "apple_app_store"):
        r = client.post(
            "/api/subscriptions/create",
            headers=_auth_header(token),
            json={"plan_id": "melo_plus_monthly", "provider": provider},
        )
        assert r.status_code == 501
