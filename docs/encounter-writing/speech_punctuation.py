"""Terminal punctuation for English live speech, shared by the kit and catalog."""
import re

# A spoken fragment still needs an ending. Allow punctuation inside closing quotes.
_END = re.compile(r"""(?<![\s.,:;!?…])(?:\.{3}|…|\.|[!?]+)["'”’)\]]*\Z""")
MESSAGE = "End each live bubble with . ! ? or ... (including short fragments)."


def missing_ending(turn, text):
    if not turn.startswith("live."):
        return False
    text = text.strip()
    return not any(ch.isalnum() for ch in text) or not _END.search(text)
