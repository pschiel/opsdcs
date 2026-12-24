"""Fetch one timestamped YouTube transcript without making repeated requests.

Run with: uv run --no-project --with youtube-transcript-api python <script> URL_OR_ID [--output FILE]
Keeps at least 30 s between requests; after a failure, do not retry right away (YouTube blocks
caption requests for a while). Captions can be auto-generated or missing.
"""

import argparse
import re
import sys
import tempfile
import time
from pathlib import Path
from urllib.parse import parse_qs, urlparse

from youtube_transcript_api import YouTubeTranscriptApi


COOLDOWN_SECONDS = 30
LAST_REQUEST = Path(tempfile.gettempdir()) / "opencode" / "youtube-transcript-last-request"
VIDEO_ID = re.compile(r"^[A-Za-z0-9_-]{11}$")


def video_id(value: str) -> str:
    if VIDEO_ID.fullmatch(value):
        return value
    url = urlparse(value)
    host = (url.hostname or "").lower()
    if host in {"youtube.com", "www.youtube.com", "m.youtube.com", "music.youtube.com"}:
        if url.path == "/watch":
            candidate = parse_qs(url.query).get("v", [""])[0]
        else:
            parts = url.path.strip("/").split("/")
            candidate = parts[1] if len(parts) == 2 and parts[0] in {"shorts", "live", "embed"} else ""
    elif host in {"youtu.be", "www.youtu.be"}:
        candidate = url.path.strip("/")
    else:
        candidate = ""
    if not VIDEO_ID.fullmatch(candidate):
        raise argparse.ArgumentTypeError("expected a YouTube video URL or 11-character video ID")
    return candidate


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("video", type=video_id, help="YouTube URL or video ID")
    parser.add_argument("--lang", default="en", help="caption language code (default: en)")
    parser.add_argument("--output", type=Path, help="save transcript to this file instead of stdout")
    args = parser.parse_args()

    if LAST_REQUEST.exists():
        elapsed = time.time() - LAST_REQUEST.stat().st_mtime
        if elapsed < COOLDOWN_SECONDS:
            print(f"Wait {COOLDOWN_SECONDS - elapsed:.0f}s before another transcript request.", file=sys.stderr)
            return 1

    LAST_REQUEST.parent.mkdir(parents=True, exist_ok=True)
    LAST_REQUEST.touch()
    try:
        transcript = YouTubeTranscriptApi().fetch(args.video, languages=[args.lang])
    except Exception as exc:
        print(f"Transcript unavailable: {exc}", file=sys.stderr)
        print("Do not retry immediately; YouTube may impose a temporary rate limit.", file=sys.stderr)
        return 1

    lines = [
        f"Video: https://www.youtube.com/watch?v={args.video}",
        f"Transcript: {transcript.language} ({transcript.language_code})",
        "Timestamps are video offsets. Subtitle text is unedited.",
        "",
    ]
    for segment in transcript:
        seconds = int(segment.start)
        lines.append(f"[{seconds // 3600:02}:{(seconds // 60) % 60:02}:{seconds % 60:02}] {segment.text}")
    text = "\n".join(lines) + "\n"
    if args.output:
        args.output.write_text(text, encoding="utf-8")
        print(f"Saved {len(transcript)} segments to {args.output}")
    else:
        sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
