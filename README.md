# MELO — Flutter UI prototype

*Leave a little lighter.*

Phase 1 of the MELO plan: every screen of the core flow, built on mock data.
No backend, no AI service, no real moderation yet.

## Status — read this first

- **Not compiled or run yet.** The sandbox this was written in had no Flutter/Dart
  SDK and no route to download one, so nothing has been through `flutter analyze`
  or run on a device. Expect to fix a few small compile errors on first run.
- **LEGAL REVIEW REQUIRED BEFORE PUBLIC LAUNCH.** Nothing here is a statement of
  legal compliance. The age gate, safety copy and crisis resources are prototype
  content.

## Run it

```bash
./run_all.sh
```

This creates the Android and iOS scaffolding, fetches packages, runs the tests,
then launches the app. Run it from the project directory.

Requires Flutter 3.22+ (Dart 3.4+). `google_fonts` fetches Manrope at runtime;
before release, bundle the font under `assets/google_fonts/` so the app works offline.

## The flow (matches project instructions §4)

Splash → Privacy & safety intro → Age gate → Anonymous identity → Intention →
Topic → Depth → Communication preference → Matching → Match found →
AI-guided conversation (15:00 timer, mutual extension) → Ended → "How do you
feel?" → "What helped?" → Private reflection (fades away) → "Leave a little
lighter." → Home.

Home also has Conversations, **Safety Center**, and **Settings** (Reduce Motion
is wired into every ambient animation, plus the OS "disable animations" flag).

In a conversation, ⋯ gives Report (8 categories) / Block / End / **Safety Help**.
Try typing `send pic` to see the Safe Rewrite flow (blocked → rewrite → you approve
→ sent).

## Layout

```
lib/
├── core/        theme, animations (orb, particles, reduce-motion), widgets,
│                state (SessionState), mock data, constants (crisis resources)
├── features/    onboarding, anonymous_identity, preferences, matching,
│                conversation, timer, ending, reflection, home, safety, settings
└── main.dart
```

`networking/`, `security/`, `authentication/`, `ai_questions/` and `extension/`
from the spec's tree are not created yet: they have nothing to hold until the
backend phase. Extension UI currently lives in `conversation/widgets/`.

## Prototype stand-ins — replace in later phases

| Here (mock) | Production |
|---|---|
| `_looksUnsafe` / `_looksLikeSafetyRisk` in `conversation_screen.dart` | **Server-side** MELO GUARD: rules → AI classifier → risk score → SAFE / REVIEW / UNSAFE. Never trust the client. |
| Canned rewrite in `safe_rewrite_sheet.dart` | FastAPI rewrite, re-checked by MELO GUARD before delivery |
| Checkbox age gate | Real age assurance + server enforcement, chosen with counsel |
| Client `Timer` + auto-accepting partner | Server-authoritative timer and extension over WebSocket/STOMP; extension only when **both** agree |
| `MockData` questions & identities | Spring Boot API + FastAPI question engine (500–1,000+ curated questions) |
| Partner never requests an extension | Add the incoming "wants to continue" → Accept / End state |
| `CrisisResources` (India: 112, Tele-MANAS 14416) | Re-verify every number, add per-country lists, clinical/safety review |

## Privacy notes

- The private reflection lives in memory only long enough to animate away, is
  cleared immediately, and is never sent anywhere. A production build must keep
  that promise end to end (no logging, analytics or sync of that text).
- Safety Center copy describes *intended* behaviour; make sure it matches what
  ships.

## Subscriptions & Payments

See [SUBSCRIPTIONS.md](SUBSCRIPTIONS.md) for the MELO Basic / MELO Plus subscription architecture, Razorpay test-mode setup, webhook configuration, environment variables, and future Google Play / Apple StoreKit integration roadmaps.
