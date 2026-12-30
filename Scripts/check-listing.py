#!/usr/bin/env python3
"""Checks the store texts against App Store Connect's limits and our own rule about other companies' names."""
import pathlib
import sys

folder = pathlib.Path(__file__).resolve().parent.parent / "store" / "text"
# file: (limit, what is counted)
limits = {
    "name.txt": (30, len),
    "subtitle.txt": (30, len),
    "promotional.txt": (170, len),
    "keywords.txt": (100, lambda text: len(text.encode())),
    "description-ios.txt": (4000, len),
    "description-mac.txt": (4000, len),
    "review-notes.txt": (4000, lambda text: len(text.encode())),
}
# Review notes are read by Apple's reviewer only, and say where the parts come from.
public = [name for name in limits if name != "review-notes.txt"]
forbidden = ["chess.com", "lichess", "android", "google"]

problems = []
for name, (limit, count) in limits.items():
    path = folder / name
    if not path.exists():
        problems.append(f"{name}: missing")
        continue
    text = path.read_text().strip()
    if not text:
        problems.append(f"{name}: empty")
    if count(text) > limit:
        problems.append(f"{name}: {count(text)} over the limit of {limit}")
    if name in public:
        problems += [f"{name}: names {word}" for word in forbidden if word in text.lower()]
    if name == "keywords.txt":
        problems += [f"{name}: '{word}' is too short" for word in text.split(",") if len(word.strip()) < 3]

print("\n".join(problems) or "The listing is within its limits.")
sys.exit(1 if problems else 0)
