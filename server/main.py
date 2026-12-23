"""FastAPI + WebSocket server for 2-person MELO conversations."""

from __future__ import annotations

import asyncio
from contextlib import asynccontextmanager
import os
import time
from typing import Any

from fastapi import FastAPI, HTTPException, Query, WebSocket, WebSocketDisconnect
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from auth import router as auth_router
from db import init_db
from moderation import check_message
from questions import get_question
from store import (
    EXTENSION_SECONDS,
    MAX_EXTENSIONS,
    MatchPreferences,
    MatchStore,
    RoomState,
)
from subscriptions.router import get_subscription_service, router as subscriptions_router

DISCONNECT_GRACE_SECONDS = float(os.getenv("MELO_DISCONNECT_GRACE_SECONDS", "3.0"))


@asynccontextmanager
async def lifespan(_app: FastAPI):
    init_db()
    get_subscription_service().seed_plans()
    yield


app = FastAPI(title="MELO Conversation Server", version="0.2.0", lifespan=lifespan)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)
app.include_router(auth_router)
app.include_router(subscriptions_router)

store = MatchStore()


class JoinMatchRequest(BaseModel):
    identity: str = Field(..., min_length=2, max_length=40)
    intention_id: str | None = None
    topic_ids: list[str] = Field(default_factory=list)
    depth_id: str | None = None
    communication_style_id: str | None = None


class ReportRequest(BaseModel):
    room_id: str
    reporter_id: str
    reported_identity: str
    category: str


@app.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok"}


@app.post("/api/match/join")
async def join_match(req: JoinMatchRequest) -> dict[str, Any]:
    prefs = MatchPreferences(
        identity=req.identity,
        intention_id=req.intention_id,
        topic_ids=req.topic_ids[:3],
        depth_id=req.depth_id,
        communication_style_id=req.communication_style_id,
    )
    ticket, room = await store.join_queue(prefs)
    if room is None:
        return {
            "status": "waiting",
            "ticket_id": ticket.ticket_id,
            "participant_id": ticket.participant_id,
        }
    return {
        "status": "matched",
        "ticket_id": ticket.ticket_id,
        "participant_id": ticket.participant_id,
        "room_id": room.room_id,
        "partner_identity": ticket.partner_identity,
        "seconds_remaining": room.seconds_remaining,
        "depth_id": room.depth_id,
    }


@app.get("/api/match/status/{ticket_id}")
async def match_status(ticket_id: str) -> dict[str, Any]:
    ticket = await store.get_ticket(ticket_id)
    if ticket is None:
        raise HTTPException(status_code=404, detail="Ticket not found")
    if ticket.room_id is None:
        return {
            "status": "waiting",
            "ticket_id": ticket.ticket_id,
            "participant_id": ticket.participant_id,
        }
    room = await store.get_room(ticket.room_id)
    return {
        "status": "matched",
        "ticket_id": ticket.ticket_id,
        "participant_id": ticket.participant_id,
        "room_id": ticket.room_id,
        "partner_identity": ticket.partner_identity,
        "seconds_remaining": room.seconds_remaining if room else 900,
        "depth_id": room.depth_id if room else (ticket.prefs.depth_id or "personal"),
    }


@app.delete("/api/match/{ticket_id}")
async def cancel_match(ticket_id: str) -> dict[str, bool]:
    cancelled = await store.cancel_ticket(ticket_id)
    return {"cancelled": cancelled}


@app.post("/api/safety/report")
async def report_user(req: ReportRequest) -> dict[str, bool]:
    await store.add_report(
        {
            "room_id": req.room_id,
            "reporter_id": req.reporter_id,
            "reported_identity": req.reported_identity,
            "category": req.category,
            "timestamp": time.time(),
        }
    )
    return {"received": True}


async def _send_safe(ws: WebSocket, payload: dict[str, Any]) -> bool:
    try:
        await ws.send_json(payload)
        return True
    except Exception:
        return False


async def _broadcast(room: RoomState, payload: dict[str, Any], exclude: str | None = None) -> None:
    for pid, ws in list(room.connections.items()):
        if pid == exclude:
            continue
        await _send_safe(ws, payload)


async def _end_room(room: RoomState, reason: str, exclude: str | None = None) -> None:
    if room.ended:
        return
    room.ended = True
    await _broadcast(room, {"type": "session_ended", "reason": reason}, exclude=exclude)
    for pid, ws in list(room.connections.items()):
        if pid == exclude:
            continue
        try:
            await ws.close()
        except Exception:
            pass
    await store.delete_room(room.room_id)


async def _run_room_timer(room: RoomState) -> None:
    try:
        while not room.ended and room.seconds_remaining > 0:
            await asyncio.sleep(1.0)
            if room.ended:
                return
            room.seconds_remaining = max(0, room.seconds_remaining - 1)
            await _broadcast(
                room,
                {"type": "timer_tick", "seconds_remaining": room.seconds_remaining},
            )
            if room.seconds_remaining == 0:
                await _end_room(room, reason="time_up")
                return
    except asyncio.CancelledError:
        return


@app.websocket("/ws/rooms/{room_id}")
async def room_websocket(
    ws: WebSocket,
    room_id: str,
    participant_id: str = Query(...),
) -> None:
    room = await store.get_room(room_id)
    if room is None or participant_id not in room.participants or room.ended:
        await ws.close(code=4404)
        return

    await ws.accept()

    # Cancel any pending disconnect grace timer for this participant.
    grace_task = room.disconnect_tasks.pop(participant_id, None)
    if grace_task and not grace_task.done():
        grace_task.cancel()

    room.connections[participant_id] = ws
    partner_id = room.partner_of(participant_id)
    partner_identity = room.participants.get(partner_id or "", "Anonymous")

    if room.timer_task is None:
        room.timer_task = asyncio.create_task(_run_room_timer(room))

    await _send_safe(
        ws,
        {
            "type": "room_state",
            "room_id": room.room_id,
            "partner_identity": partner_identity,
            "seconds_remaining": room.seconds_remaining,
            "extensions_granted": room.extensions_granted,
            "partner_connected": bool(partner_id and partner_id in room.connections),
            "initial_question": get_question(room.depth_id, 0),
        },
    )

    if partner_id and partner_id in room.connections:
        await _send_safe(
            room.connections[partner_id],
            {"type": "partner_joined", "partner_identity": room.participants[participant_id]},
        )

    # Flush any messages sent while this participant was still connecting.
    for queued in room.pending_deliveries.pop(participant_id, []):
        await _send_safe(ws, queued)

    try:
        while not room.ended:
            data = await ws.receive_json()
            msg_type = data.get("type")

            if msg_type == "message":
                text = str(data.get("text", "")).strip()
                if not text or len(text) > 1000:
                    continue

                mod = check_message(text)
                if not mod.safe:
                    await _send_safe(
                        ws,
                        {
                            "type": "message_blocked",
                            "original": text,
                            "suggested_rewrite": mod.suggested_rewrite,
                        },
                    )
                    continue

                await _send_safe(
                    ws,
                    {
                        "type": "message_ack",
                        "text": text,
                        "safety_risk": mod.safety_risk,
                    },
                )

                partner_payload = {"type": "partner_message", "text": text}
                if partner_id and partner_id in room.connections:
                    await _send_safe(room.connections[partner_id], partner_payload)
                elif partner_id:
                    room.pending_deliveries.setdefault(partner_id, []).append(partner_payload)

                room.message_count += 1
                if room.message_count % 2 == 0:
                    next_q = get_question(room.depth_id, room.next_question_idx)
                    if next_q is not None:
                        room.next_question_idx += 1
                        q_payload = {"type": "ai_question", "text": next_q}
                        await _broadcast(room, q_payload)

            elif msg_type == "extend_request":
                if room.extensions_granted >= MAX_EXTENSIONS:
                    continue
                room.extension_requests.add(participant_id)
                if len(room.extension_requests) >= 2:
                    room.seconds_remaining += EXTENSION_SECONDS
                    room.extensions_granted += 1
                    room.extension_requests.clear()
                    await _broadcast(
                        room,
                        {
                            "type": "extension_granted",
                            "seconds_remaining": room.seconds_remaining,
                            "extensions_granted": room.extensions_granted,
                        },
                    )
                else:
                    await _send_safe(ws, {"type": "extension_pending"})
                    if partner_id and partner_id in room.connections:
                        await _send_safe(
                            room.connections[partner_id],
                            {"type": "partner_requested_extension"},
                        )

            elif msg_type == "extend_cancel":
                room.extension_requests.discard(participant_id)

            elif msg_type in ("end", "block"):
                reason = "blocked" if msg_type == "block" else "partner_left"
                await _end_room(room, reason=reason, exclude=participant_id)
                break

    except WebSocketDisconnect:
        room.connections.pop(participant_id, None)
        if not room.ended:
            if DISCONNECT_GRACE_SECONDS <= 0:
                await _end_room(room, reason="partner_left", exclude=participant_id)
            else:
                async def _delayed_end() -> None:
                    try:
                        await asyncio.sleep(DISCONNECT_GRACE_SECONDS)
                        if not room.ended and participant_id not in room.connections:
                            await _end_room(room, reason="partner_left", exclude=participant_id)
                    except asyncio.CancelledError:
                        return

                room.disconnect_tasks[participant_id] = asyncio.create_task(_delayed_end())
    except Exception:
        room.connections.pop(participant_id, None)
