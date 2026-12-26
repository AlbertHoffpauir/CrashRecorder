# Fury's Crash Recorder

**Retired.** This addon is now part of [Fury's Quality of Life](https://github.com/AlbertHoffpauir/Fury-s-Quality-of-Life): its Addon checker does the same job. This repository stays as history and gets no more updates.

This addon's code was written with the assistance of an AI coding assistant (Claude by Anthropic), working from my designs and instructions. I test it in game on my own characters.

A small flight recorder for The Elder Scrolls Online. I wrote it as a test tool while hunting game crashes.

**This is for my own use and is not supported.** It is shared as is, in case it helps someone else. It is not on ESOUI or Minion, and I don't take requests or bug reports for it.

Current version: **2026.12.23.02**.

## What it does

- Keeps a short running record of the session: one line a minute (zone, frame rate, ping, Lua memory, item changes) and the last 60 things that happened (banks, crafting stations, windows, loading screens, Lua errors).
- Asks the game about once a minute to write that record to disk. The game decides when it really writes, so after a crash to desktop the record ends at the last write: the minutes before are there, the very last ones may not be. The chat line at your next login says where the record ends.
- At your next login, tells you in chat when the session before did not end with a logout, quit or reload, and whether that looks like a crash or an AFK timeout.
- Notes every freeze: when, how long, ping, Lua memory before and after, and whether the game itself stopped (a second or more) or a busy fight simply sent nothing (two seconds or more: the connection or the server). It can't say which addon or program caused it.
- `/crashrec` shows that it is running, and the last freeze.

It keeps the last six sessions, and on top of those the last five that looked like a crash, in `SavedVariables\FurysCrashRecorder.lua`. That file holds your account and character names, so look through it before you share it with anyone.

## Install

Copy the `FurysCrashRecorder` folder into `Documents\Elder Scrolls Online\live\AddOns`. It needs no libraries.

## License

[PolyForm Noncommercial 1.0.0](LICENSE)
