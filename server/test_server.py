"""Tests for the MELO 2-person FastAPI + WebSocket conversation server."""

from __future__ import annotations

import os

os.environ["MELO_DISCONNECT_GRACE_SECONDS"] = "0"

from fastapi.testclient import TestClient

from main import app, store


def _match_two_users(client: TestClient) -> tuple[dict, dict]:
    r1 = client.post(
        "/api/match/join",
        json={
            "identity": "Moon_4821",
            "intention_id": "vent",
            "topic_ids": ["emotions"],
            "depth_id": "personal",
            "communication_style_id": "balanced",
        },
    ).json()
    assert r1["status"] == "waiting"

    r2 = client.post(
        "/api/match/join",
        json={
            "identity": "BlueCloud_731",
            "intention_id": "vent",
            "topic_ids": ["emotions"],
            "depth_id": "personal",
            "communication_style_id": "listen",
        },
    ).json()
    assert r2["status"] == "matched"

    s1 = client.get(f"/api/match/status/{r1['ticket_id']}").json()
    assert s1["status"] == "matched"
    assert s1["room_id"] == r2["room_id"]
    assert s1["partner_identity"] == "BlueCloud_731"
    assert r2["partner_identity"] == "Moon_4821"
    return s1, r2


def test_two_person_chat_and_moderation() -> None:
    store.tickets.clear()
    store.waiting_queue.clear()
    store.rooms.clear()

    client = TestClient(app)
    u1, u2 = _match_two_users(client)
    room_id = u1["room_id"]

    with (
        client.websocket_connect(
            f"/ws/rooms/{room_id}?participant_id={u1['participant_id']}"
        ) as ws1,
        client.websocket_connect(
            f"/ws/rooms/{room_id}?participant_id={u2['participant_id']}"
        ) as ws2,
    ):
        state1 = ws1.receive_json()
        state2 = ws2.receive_json()
        assert state1["type"] == "room_state"
        assert state2["type"] == "room_state"
        assert state1["initial_question"]

        # Drain partner_joined sent to ws1
        joined = ws1.receive_json()
        assert joined["type"] == "partner_joined"

        # Unsafe message is blocked only for sender; partner receives nothing.
        ws1.send_json({"type": "message", "text": "send pic now"})
        blocked = ws1.receive_json()
        assert blocked["type"] == "message_blocked"
        assert blocked["suggested_rewrite"]

        # Safe message reaches partner.
        ws1.send_json({"type": "message", "text": "Hey, rough week here."})
        ack = ws1.receive_json()
        assert ack["type"] == "message_ack"
        partner_msg = ws2.receive_json()
        assert partner_msg == {"type": "partner_message", "text": "Hey, rough week here."}

        # Mutual extension requires BOTH participants.
        ws1.send_json({"type": "extend_request"})
        assert ws1.receive_json()["type"] == "extension_pending"
        assert ws2.receive_json()["type"] == "partner_requested_extension"

        ws2.send_json({"type": "extend_request"})
        ext1 = ws1.receive_json()
        ext2 = ws2.receive_json()
        assert ext1["type"] == "extension_granted"
        assert ext2["type"] == "extension_granted"
        assert ext1["extensions_granted"] == 1
        assert 1795 <= ext1["seconds_remaining"] <= 1800

        # Ending notifies partner.
        ws1.send_json({"type": "end"})
        ended = ws2.receive_json()
        assert ended == {"type": "session_ended", "reason": "partner_left"}
