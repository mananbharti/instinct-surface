# Instinct Now

Shows what Instinct is doing on the Home Screen, the Lock Screen and in the Dynamic Island. A tap opens Instinct.

## Install

`InstinctNow.ipa` is unsigned. Install it with SideStore, AltStore or Sideloadly, which sign it with your own Apple ID. A free Apple ID's signature lasts seven days, then the installer has to refresh it.

1. Open the app once and allow location "While Using". It is only what keeps the app running while a task runs; no location is ever read.
2. Send Instinct the text in `Tell Instinct.txt`.
3. Add the widgets from the Home Screen and Lock Screen galleries.

## How it works

Instinct posts a line of JSON to an [ntfy](https://ntfy.sh) topic. The app and the widgets read that topic themselves.

    curl -d '{"state":"coding","line":"Wiring the form.","task":"Clinic site","step":3,"of":7}' ntfy.sh/<topic>

Only `state` is required. The topic name is the only thing keeping the feed private, so it lives in `Feed.xcconfig`, outside git.

| When | What it says |
| --- | --- |
| A running task has been silent for 15 minutes | No word since 14:02. |
| A result is two hours old | Nothing since 14:02. |
| The feed cannot be reached | Can’t check on Instinct. |
| Instinct did not open | Instinct didn’t open. Is it installed? |

`Reading.face(at:)` in `Shared/Status.swift` makes all of those decisions for every surface.

## The drawings

`drawings/` holds the originals. `Tools/make_assets.py` cuts them into asset catalogs without changing a chalk pixel, and `Tools/check.py` proves it. `Widgets/ChalkLoop.swift` explains how the loop plays in a Live Activity while the app is closed.

## Build

On a Mac with Xcode 27: `brew install xcodegen`, copy `Feed.example.xcconfig` to `Feed.xcconfig` and fill in a topic, then run `Tools/build-ipa.sh`.

Without a Mac: every push builds the .ipa and runs the tests on GitHub. That .ipa has a placeholder for the feed, so put yours in with `python3 Tools/set-feed.py downloaded.ipa InstinctNow.ipa`.
