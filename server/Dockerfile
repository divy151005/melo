FROM python:3.12-slim

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY main.py moderation.py questions.py store.py db.py auth.py rate_limit.py ./
COPY subscriptions/ ./subscriptions/
COPY migrations/ ./migrations/

ENV PYTHONUNBUFFERED=1
ENV PORT=8000

EXPOSE 8000

# Single worker keeps in-memory matchmaking queue and rooms consistent.
# Configure REDIS_URL if scaling beyond one worker/instance.
CMD ["sh", "-c", "uvicorn main:app --host 0.0.0.0 --port ${PORT:-8000} --workers 1"]
