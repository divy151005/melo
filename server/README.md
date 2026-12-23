# MELO Conversation Server (FastAPI + WebSockets)

Handles 2-person matchmaking, real-time WebSocket chat, server-authoritative timers, mutual session extensions, AI-guided prompts, and server-side MELO GUARD moderation.

## Run locally

```bash
cd server
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
uvicorn main:app --reload --host 0.0.0.0 --port 8000
```

Run tests:
```bash
pytest -v
```

### Optional Redis (multi-worker / production)
In-memory room & queue storage works out of the box for local testing. To persist room state and reports in Redis:
```bash
export REDIS_URL="redis://localhost:6379/0"
uvicorn main:app --host 0.0.0.0 --port 8000
```
