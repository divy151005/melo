"""FastAPI routes for MELO subscriptions and Razorpay webhooks."""

from __future__ import annotations

from typing import Any

from fastapi import APIRouter, Depends, Header, Request

from auth import AuthUser, get_current_user
from rate_limit import client_ip, rate_limiter
from subscriptions.models import (
    CancelSubscriptionRequest,
    CreateSubscriptionRequest,
    CreateSubscriptionResponse,
    EntitlementResponse,
    PlansListResponse,
    TransactionsResponse,
    VerifyPaymentRequest,
)
from subscriptions.service import SubscriptionService

router = APIRouter(tags=["subscriptions"])

_service_singleton: SubscriptionService | None = None


def get_subscription_service() -> SubscriptionService:
    global _service_singleton
    if _service_singleton is None:
        _service_singleton = SubscriptionService()
    return _service_singleton


def set_subscription_service(service: SubscriptionService | None) -> None:
    """Allows tests to inject mock provider adapters cleanly."""
    global _service_singleton
    _service_singleton = service


@router.get("/api/subscriptions/plans", response_model=PlansListResponse)
async def list_plans(
    service: SubscriptionService = Depends(get_subscription_service),
) -> PlansListResponse:
    return service.list_plans()


@router.get("/api/subscriptions/me", response_model=EntitlementResponse)
async def get_my_subscription(
    user: AuthUser = Depends(get_current_user),
    service: SubscriptionService = Depends(get_subscription_service),
) -> EntitlementResponse:
    return service.get_entitlement(user.id)


@router.post("/api/subscriptions/create", response_model=CreateSubscriptionResponse)
async def create_subscription(
    req: CreateSubscriptionRequest,
    request: Request,
    user: AuthUser = Depends(get_current_user),
    service: SubscriptionService = Depends(get_subscription_service),
) -> CreateSubscriptionResponse:
    rate_limiter.check(f"sub:create:{user.id}", max_requests=10, window_seconds=60)
    rate_limiter.check(f"sub:create_ip:{client_ip(request)}", max_requests=20, window_seconds=60)
    return await service.create_subscription(
        user_id=user.id,
        user_email=user.email,
        plan_id=req.plan_id,
        provider=req.provider,
    )


@router.post("/api/subscriptions/verify", response_model=EntitlementResponse)
async def verify_payment(
    req: VerifyPaymentRequest,
    user: AuthUser = Depends(get_current_user),
    service: SubscriptionService = Depends(get_subscription_service),
) -> EntitlementResponse:
    rate_limiter.check(f"sub:verify:{user.id}", max_requests=20, window_seconds=60)
    return await service.verify_payment(
        user_id=user.id,
        provider=req.provider,
        provider_subscription_id=req.provider_subscription_id,
        provider_payment_id=req.provider_payment_id,
        signature=req.signature,
    )


@router.post("/api/subscriptions/cancel", response_model=EntitlementResponse)
async def cancel_subscription(
    req: CancelSubscriptionRequest,
    user: AuthUser = Depends(get_current_user),
    service: SubscriptionService = Depends(get_subscription_service),
) -> EntitlementResponse:
    rate_limiter.check(f"sub:cancel:{user.id}", max_requests=10, window_seconds=60)
    return await service.cancel_subscription(
        user_id=user.id, cancel_at_cycle_end=req.cancel_at_cycle_end
    )


@router.post("/api/subscriptions/refresh", response_model=EntitlementResponse)
async def refresh_subscription(
    user: AuthUser = Depends(get_current_user),
    service: SubscriptionService = Depends(get_subscription_service),
) -> EntitlementResponse:
    rate_limiter.check(f"sub:refresh:{user.id}", max_requests=30, window_seconds=60)
    return await service.refresh_entitlement(user_id=user.id)


@router.post("/api/subscriptions/restore", response_model=EntitlementResponse)
async def restore_subscription(
    user: AuthUser = Depends(get_current_user),
    service: SubscriptionService = Depends(get_subscription_service),
) -> EntitlementResponse:
    rate_limiter.check(f"sub:restore:{user.id}", max_requests=20, window_seconds=60)
    return await service.refresh_entitlement(user_id=user.id)


@router.get("/api/subscriptions/transactions", response_model=TransactionsResponse)
async def get_transactions(
    user: AuthUser = Depends(get_current_user),
    service: SubscriptionService = Depends(get_subscription_service),
) -> TransactionsResponse:
    return service.get_transactions(user_id=user.id)


@router.post("/api/webhooks/razorpay")
async def razorpay_webhook(
    request: Request,
    x_razorpay_signature: str = Header(default="", alias="X-Razorpay-Signature"),
    service: SubscriptionService = Depends(get_subscription_service),
) -> dict[str, Any]:
    rate_limiter.check(f"webhook:rzp:{client_ip(request)}", max_requests=120, window_seconds=60)
    # Read exact raw bytes before JSON parsing for HMAC signature verification.
    raw_body = await request.body()
    headers = {k.lower(): v for k, v in request.headers.items()}
    return service.process_razorpay_webhook(
        raw_body=raw_body,
        headers=headers,
        signature=x_razorpay_signature,
    )
