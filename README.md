# Fury's Crash Recorder

This addon's code was written with the assistance of an AI coding assistant (Claude by Anthropic), working from my designs and instructions. I test it in game on my own characters.

A small flight recorder for The Elder Scrolls Online. I wrote it as a test tool while hunting game crashes.

**This is for my own use and is not supported.** It is shared as is, in case it helps someone else. It is not on ESOUI or Minion, and I don't take requests or bug reports for it.

Current version: **2026.12.16.01**.

## What it does

- Keeps a short running record of the session: one line a minute (zone, frame rate, ping, Lua memory, item changes) and the last 60 things that happened (banks, crafting stations, windows, loading screens, Lua errors).
- Asks the game to write that record to disk about once a minute, so it is still there after a crash to desktop.
- At your next login, tells you in chat when the session before did not end with a logout, quit or reload, and whether that looks like a crash or an AFK timeout.
- `/crashrec` shows that it is running.

It keeps the last six sessions in `SavedVariables\FurysCrashRecorder.lua`. That file holds your account and character names, so look through it before you share it with anyone.

## Install

Copy the `FurysCrashRecorder` folder into `Documents\Elder Scrolls Online\live\AddOns`. It needs no libraries.

## License

[PolyForm Noncommercial 1.0.0](LICENSE)
