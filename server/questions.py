"""AI-guided conversation prompt bank for MELO rooms."""

QUESTION_BANK: dict[str, list[str]] = {
    "light": [
        "What's something small that made you smile this week?",
        "If today had a soundtrack, what would be playing right now?",
        "What's a tiny win you don't usually give yourself credit for?",
        "What's something you're quietly looking forward to?",
    ],
    "personal": [
        "What's something you've been worried about recently?",
        "What part of your future feels heaviest or most uncertain right now?",
        "Who's someone who's shaped how you see yourself?",
        "What's something you needed to hear lately, that no one said?",
    ],
    "deep": [
        "What's something you've never said out loud before?",
        "What would you tell yourself a year ago, if you could?",
        "What does 'enough' look like for you right now?",
        "What part of yourself are you still learning to be gentle with?",
    ],
}


def get_question(depth_id: str | None, index: int) -> str | None:
    """Return the question at `index` for the room's depth, or None if exhausted."""
    bank = QUESTION_BANK.get(depth_id or "personal", QUESTION_BANK["personal"])
    if 0 <= index < len(bank):
        return bank[index]
    return None
