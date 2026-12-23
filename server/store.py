"""Room, matchmaking ticket, and report storage (in-memory by default, optional Redis)."""

from __future__ import annotations

import asyncio
import json
import os
import time
import uuid
from dataclasses import dataclass, field
from typing import Any

from fastapi import WebSocket

SESSION_SECONDS_INITIAL = 15 * 60
EXTENSION_SECONDS = 15 * 60
MAX_EXTENSIONS = 3


@dataclass
class MatchPreferences:
    identity: str
    intention_id: str | None = None
    topic_ids: list[str] = field(default_factory=list)
    depth_id: str | None = None
    communication_style_id: str | None = None


@dataclass
class MatchTicket:
    ticket_id: str
    participant_id: str
    prefs: MatchPreferences
    created_at: float = field(default_factory=time.monotonic)
    room_id: str | None = None
    partner_identity: str | None = None


@dataclass
class RoomState:
    room_id: str
    participants: dict[str, str]  # participant_id -> identity
    depth_id: str
    seconds_remaining: int = SESSION_SECONDS_INITIAL
    extensions_granted: int = 0
    extension_requests: set[str] = field(default_factory=set)
    connections: dict[str, WebSocket] = field(default_factory=dict)
    pending_deliveries: dict[str, list[dict[str, Any]]] = field(default_factory=dict)
    message_count: int = 0
    next_question_idx: int = 1  # index 0 is sent on room_state
    ended: bool = False
    timer_task: asyncio.Task[None] | None = None
    disconnect_tasks: dict[str, asyncio.Task[None]] = field(default_factory=dict)

    def partner_of(self, participant_id: str) -> str | None:
        for pid in self.participants:
            if pid != participant_id:
                return pid
        return None


class MatchStore:
    """Thread-safe/async-safe store for waiting tickets, active rooms, and reports."""

    def __init__(self) -> None:
        self._lock = asyncio.Lock()
        self.tickets: dict[str, MatchTicket] = {}
        self.waiting_queue: list[str] = []  # list of ticket_ids
        self.rooms: dict[str, RoomState] = {}
        self.reports: list[dict[str, Any]] = []

        redis_url = os.getenv("REDIS_URL")
        self._redis = None
        if redis_url:
            try:
                import redis.asyncio as aioredis  # type: ignore

                self._redis = aioredis.from_url(redis_url, decode_responses=True)
            except Exception:
                self._redis = None

    @staticmethod
    def _compatibility_score(a: MatchPreferences, b: MatchPreferences) -> int:
        score = 0
        if a.depth_id and a.depth_id == b.depth_id:
            score += 3
        if a.intention_id and a.intention_id == b.intention_id:
            score += 2
        overlap = set(a.topic_ids) & set(b.topic_ids)
        score += len(overlap)
        if {a.communication_style_id, b.communication_style_id} == {"talk", "listen"}:
            score += 2
        return score

    async def join_queue(self, prefs: MatchPreferences) -> tuple[MatchTicket, RoomState | None]:
        async with self._lock:
            ticket_id = uuid.uuid4().hex
            participant_id = uuid.uuid4().hex
            ticket = MatchTicket(
                ticket_id=ticket_id,
                participant_id=participant_id,
                prefs=prefs,
            )
            self.tickets[ticket_id] = ticket

            # Find best waiting partner (any waiting peer can match so 2 users never get stuck).
            best_idx: int | None = None
            best_score = -1
            for idx, waiting_tid in enumerate(self.waiting_queue):
                candidate = self.tickets.get(waiting_tid)
                if candidate is None or candidate.room_id is not None:
                    continue
                score = self._compatibility_score(prefs, candidate.prefs)
                if score > best_score:
                    best_score = score
                    best_idx = idx

            if best_idx is None:
                self.waiting_queue.append(ticket_id)
                return ticket, None

            partner_tid = self.waiting_queue.pop(best_idx)
            partner_ticket = self.tickets[partner_tid]

            room_id = uuid.uuid4().hex[:12]
            depth_id = prefs.depth_id or partner_ticket.prefs.depth_id or "personal"
            room = RoomState(
                room_id=room_id,
                participants={
                    partner_ticket.participant_id: partner_ticket.prefs.identity,
                    ticket.participant_id: ticket.prefs.identity,
                },
                depth_id=depth_id,
            )
            self.rooms[room_id] = room

            partner_ticket.room_id = room_id
            partner_ticket.partner_identity = ticket.prefs.identity
            ticket.room_id = room_id
            ticket.partner_identity = partner_ticket.prefs.identity

            await self._sync_room_redis(room)
            return ticket, room

    async def get_ticket(self, ticket_id: str) -> MatchTicket | None:
        async with self._lock:
            return self.tickets.get(ticket_id)

    async def cancel_ticket(self, ticket_id: str) -> bool:
        async with self._lock:
            if ticket_id in self.waiting_queue:
                self.waiting_queue.remove(ticket_id)
            ticket = self.tickets.pop(ticket_id, None)
            return ticket is not None

    async def get_room(self, room_id: str) -> RoomState | None:
        async with self._lock:
            return self.rooms.get(room_id)

    async def delete_room(self, room_id: str) -> None:
        async with self._lock:
            room = self.rooms.pop(room_id, None)
            if room and room.timer_task and not room.timer_task.done():
                room.timer_task.cancel()
            if room:
                for task in room.disconnect_tasks.values():
                    if not task.done():
                        task.cancel()
            if self._redis is not None:
                try:
                    await self._redis.delete(f"melo:room:{room_id}")
                except Exception:
                    pass

    async def add_report(self, report: dict[str, Any]) -> None:
        async with self._lock:
            self.reports.append(report)
            if self._redis is not None:
                try:
                    await self._redis.rpush("melo:reports", json.dumps(report))
                except Exception:
                    pass

    async def _sync_room_redis(self, room: RoomState) -> None:
        if self._redis is None:
            return
        try:
            await self._redis.set(
                f"melo:room:{room.room_id}",
                json.dumps(
                    {
                        "room_id": room.room_id,
                        "participants": room.participants,
                        "depth_id": room.depth_id,
                        "seconds_remaining": room.seconds_remaining,
                        "extensions_granted": room.extensions_granted,
                    }
                ),
                ex=3600,
            )
        except Exception:
            pass
