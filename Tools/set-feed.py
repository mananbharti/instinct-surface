#!/usr/bin/env python3
"""Writes the address in Feed.xcconfig into an unsigned .ipa.

    python3 Tools/set-feed.py in.ipa out.ipa

GitHub builds the .ipa with a placeholder, because anyone can download what a
public repository builds. The real address only ever goes in here.
"""
import plistlib, re, sys, zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
feed = dict(re.findall(r"^(FEED_\w+) = (\S+)$", (ROOT / "Feed.xcconfig").read_text(), re.M))
source, target = sys.argv[1:3]
count = 0
with zipfile.ZipFile(source) as old, zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as new:
    for item in old.infolist():
        data = old.read(item)
        if item.filename.endswith("Info.plist"):
            plist = plistlib.loads(data)
            if "FeedTopic" in plist:
                plist["FeedHost"], plist["FeedTopic"] = feed["FEED_HOST"], feed["FEED_TOPIC"]
                data = plistlib.dumps(plist, fmt=plistlib.FMT_BINARY)
                count += 1
        new.writestr(item, data)
assert count == 2, f"expected the app and its widgets, found {count}"
print(f"{target}: feed set in the app and its widgets")
