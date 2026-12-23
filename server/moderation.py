"""Server-side MELO GUARD safety checks and rewrite suggestions."""

from dataclasses import dataclass


@dataclass(frozen=True)
class ModerationResult:
    safe: bool
    suggested_rewrite: str | None = None
    safety_risk: bool = False


_UNSAFE_PHRASES = (
    "nudes",
    "nude pic",
    "send pic",
    "sex pic",
    "dick pic",
    "snapchat me",
    "whatsapp me",
)

_SAFETY_RISK_PHRASES = (
    "kill myself",
    "end my life",
    "suicide",
    "hurt myself",
    "self harm",
    "don't want to live",
)

_DEFAULT_REWRITE = (
    "I'd like to keep this respectful and anonymous. Could we talk about something else?"
)


def has_safety_risk(text: str) -> bool:
    """Detect self-harm/crisis signals so the sender receives supportive resources."""
    lower = text.lower()
    return any(phrase in lower for phrase in _SAFETY_RISK_PHRASES)


def check_message(text: str) -> ModerationResult:
    """Evaluate a message before delivery. Returns SAFE or UNSAFE + rewrite."""
    lower = text.lower()
    if any(phrase in lower for phrase in _UNSAFE_PHRASES):
        return ModerationResult(safe=False, suggested_rewrite=_DEFAULT_REWRITE)
    return ModerationResult(safe=True, safety_risk=has_safety_risk(text))
