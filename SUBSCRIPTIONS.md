# MELO Subscriptions & Payment Architecture

MELO uses a **provider-independent subscription and entitlement system** so the mobile app only ever asks the MELO backend whether an account has `MELO Plus` access — regardless of whether the user paid via Razorpay (direct APK), Google Play Billing (future Play Store), or Apple StoreKit (future iOS App Store).

## Architecture Overview

```text
MELO Mobile App (Flutter)
        │
        ▼  (HTTPS + Bearer JWT)
MELO Backend (FastAPI)
        │
        ├── Auth Service (/api/auth/*)
        │     Private billing account (email + scrypt password hash, HMAC JWT)
        │     Never exposed to chat partners — anonymous chat stays anonymous.
        │
        └── Subscription Service (/api/subscriptions/* & /api/webhooks/*)
              │
              ├── RazorpayAdapter (active for direct APK, test mode first)
              ├── GooglePlayBillingAdapter (future stub — HTTP 501)
              └── AppleStoreKitAdapter (future stub — HTTP 501)
                      │
                      ▼
        Central Subscription Database (SQLite default / PostgreSQL schema provided)
              users · subscription_plans · subscriptions · payment_transactions
              webhook_events · subscription_audit_logs
```

## Safety & Pricing Principles

- **Always free:** Anonymous conversations, standard matching, basic AI prompts, reporting, blocking, emergency guidance, essential safety tools, and basic reflection.
- **MELO Plus (configured on the backend, never hardcoded in the app):**
  - Monthly: `₹149/month` (`MELO_PLAN_MONTHLY_AMOUNT_MINOR=14900`)
  - Annual: `₹999/year` (`MELO_PLAN_ANNUAL_AMOUNT_MINOR=99900`)
- **Single source of truth:** `server/subscriptions/entitlement.py` (`get_user_entitlement` and `require_melo_plus`). Only verified `ACTIVE` subscriptions (plus paid-through `CANCELLED` periods and `PAST_DUE` within the explicit grace window) unlock `MELO Plus`.

## Database & Migrations

- **Default (local / quick start):** SQLite at `MELO_DB_PATH` (defaults to `server/data/melo.db`) with WAL mode, foreign keys, UTC ISO-8601 timestamps, unique constraints, and automatic idempotent migrations on FastAPI startup (`server/db.py`).
- **PostgreSQL (recommended for production scale):** See `server/migrations/001_subscriptions_postgres.sql`.
- **Important Render free-tier note:** Render's free web service uses an **ephemeral filesystem**. Local SQLite files reset on restarts/redeploys. Before enabling real payments, attach a **Render Persistent Disk** pointing `MELO_DB_PATH` to the mounted path, or migrate to **Render PostgreSQL**.

## Environment Variables

Copy `server/.env.example` to `server/.env` locally (never commit real secrets):

| Variable | Purpose |
|---|---|
| `MELO_JWT_SECRET` | Random secret signing login tokens (**required in production**) |
| `MELO_JWT_TTL_DAYS` | Token lifetime in days (default `30`) |
| `MELO_DB_PATH` | SQLite file path (default `data/melo.db`) |
| `MELO_PAYMENTS_MODE` | `test` (default) or `live` |
| `MELO_ALLOW_LIVE_PAYMENTS` | Must be `true` **and** paired with `rzp_live_` keys to allow live charges |
| `SUBSCRIPTION_GRACE_DAYS` | Days of access kept during failed renewal retries (default `3`) |
| `MELO_SUBSCRIPTION_CURRENCY` | Default `INR` |
| `MELO_PLAN_MONTHLY_AMOUNT_MINOR` | Monthly price in paise (`14900` = ₹149) |
| `MELO_PLAN_ANNUAL_AMOUNT_MINOR` | Annual price in paise (`99900` = ₹999) |
| `RAZORPAY_KEY_ID` | Razorpay public key ID (`rzp_test_...` for test mode) |
| `RAZORPAY_KEY_SECRET` | Razorpay secret (**backend only — never in Flutter**) |
| `RAZORPAY_WEBHOOK_SECRET` | Secret configured on the Razorpay webhook |
| `RAZORPAY_PLAN_ID_MONTHLY` | Razorpay Dashboard Plan ID (`plan_...`) for ₹149/month |
| `RAZORPAY_PLAN_ID_ANNUAL` | Razorpay Dashboard Plan ID (`plan_...`) for ₹999/year |
| `RAZORPAY_MANAGEMENT_URL` | Customer-facing billing management link |
| `MELO_TERMS_URL` | Public Terms of Service URL |
| `MELO_PRIVACY_URL` | Public Privacy Policy URL |

## API Endpoints

- `POST /api/auth/register` — create private billing account (`email`, `password` ≥ 8 chars)
- `POST /api/auth/login` — sign in and receive Bearer JWT
- `GET /api/auth/me` — authenticated user info
- `GET /api/subscriptions/plans` — public, backend-driven plan catalog & comparison
- `GET /api/subscriptions/me` — authenticated central entitlement state
- `POST /api/subscriptions/create` — start subscription checkout (returns public checkout payload only)
- `POST /api/subscriptions/verify` — verify HMAC signature **and** re-fetch status from Razorpay API before unlocking
- `POST /api/subscriptions/cancel` — cancel auto-renewal (preserves paid access until `expiry_date`)
- `POST /api/subscriptions/refresh` — reconcile subscription with provider
- `POST /api/subscriptions/restore` — restore entitlement on reinstall / second device
- `GET /api/subscriptions/transactions` — authenticated user's own payment history
- `POST /api/webhooks/razorpay` — raw-body HMAC-verified webhook with `X-Razorpay-Event-Id` idempotency

## Razorpay Dashboard & Webhook Setup (Test Mode)

1. Sign in to the [Razorpay Dashboard](https://dashboard.razorpay.com/) and stay in **Test Mode**.
2. Go to **Account & Settings → API Keys** and generate a Test Key pair (`RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`).
3. Go to **Subscriptions → Plans → Create New Plan**:
   - Monthly plan: `₹149`, billing every `1 month` → copy `plan_...` into `RAZORPAY_PLAN_ID_MONTHLY`.
   - Annual plan: `₹999`, billing every `1 year` → copy `plan_...` into `RAZORPAY_PLAN_ID_ANNUAL`.
4. Go to **Account & Settings → Webhooks → Add New Webhook**:
   - Webhook URL: `https://melo-server-oyme.onrender.com/api/webhooks/razorpay`
   - Secret: generate a strong random string and set `RAZORPAY_WEBHOOK_SECRET`.
   - Enable events:
     - `subscription.authenticated`
     - `subscription.activated`
     - `subscription.charged`
     - `subscription.pending`
     - `subscription.halted`
     - `subscription.cancelled`
     - `subscription.completed`
     - `subscription.expired`
     - `payment.failed`
     - `refund.processed`
     - `payment.dispute.created`
     - `payment.dispute.lost`
5. Add all variables in **Render → Environment** and keep `MELO_PAYMENTS_MODE=test` and `MELO_ALLOW_LIVE_PAYMENTS=false` until you explicitly decide to go live.

## Cancellation & Refund Handling

- **Cancellation:** Calls Razorpay `cancel_at_cycle_end=1`. Status moves to `CANCELLED`, `auto_renew=false`, and paid access remains active until `expiry_date`. Once `expiry_date` passes, the entitlement engine automatically transitions the subscription to `EXPIRED` and reverts the user to `MELO Basic`.
- **Failed renewals:** Status moves to `PAST_DUE` with `grace_period_until = now + SUBSCRIPTION_GRACE_DAYS`. A successful retry webhook (`subscription.charged`) restores `ACTIVE`; expiry of the grace window reverts to `EXPIRED`.
- **Refunds & chargebacks:** `refund.processed` / `payment.dispute.created` / `payment.dispute.lost` immediately transition the subscription to `REFUNDED` and revoke `MELO Plus` entitlement.

## Running Tests Locally

Backend:
```powershell
cd server
.\.venv\Scripts\python.exe -m pytest -v
```

Flutter:
```powershell
flutter pub get
flutter analyze
flutter test
```

## Future Google Play Billing Roadmap

Adapter scaffold: `server/subscriptions/providers/google_play_adapter.py` (currently returns HTTP `501` — no fake purchases).

Before launching on Google Play:
- Configure `melo_plus_monthly` and `melo_plus_annual` subscription products in Google Play Console.
- Implement purchase token verification via Google Play Developer API (`purchases.subscriptionsv2.get`).
- Acknowledge new purchases within 3 days.
- Subscribe to Real-time Developer Notifications (RTDN) via Cloud Pub/Sub and map lifecycle events into the existing central DB.
- Verify compliance with Google Play Billing policies (and any applicable alternative billing programme) before deciding whether Razorpay checkout is shown in the Play build.

## Future Apple App Store / StoreKit Roadmap

Adapter scaffold: `server/subscriptions/providers/apple_storekit_adapter.py` (currently returns HTTP `501` — no fake purchases).

Before launching on iOS:
- Create auto-renewable subscription products (`melo_plus_monthly`, `melo_plus_annual`) in App Store Connect.
- Implement StoreKit 2 on iOS with server-side JWS transaction verification via App Store Server API.
- Handle App Store Server Notifications v2 (`SUBSCRIBED`, `DID_RENEW`, `DID_FAIL_TO_RENEW`, `GRACE_PERIOD_EXPIRED`, `DID_CHANGE_RENEWAL_STATUS`, `EXPIRED`, `REFUND`, `REVOKE`).
- Sync into the same central `subscriptions` database so eligible active entitlements work seamlessly across platforms.
