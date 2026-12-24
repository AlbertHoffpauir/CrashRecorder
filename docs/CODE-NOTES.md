# Code notes

Why Fury's Crash Recorder works the way it does. The code keeps short comments; the longer reasons live here.

## The saved file

- One saved file for the whole PC (`FurysCrashRecorder_SV`), read afterwards from outside the game. It is not split by server on purpose: a crash is a PC event, and the sessions list is one timeline.
- The recorder asks the game about once a minute to write its record. The game decides when it really writes (it can be minutes later, and nothing tells an addon that it did), so after a crash to desktop the record ends at the game's last write: the slow picture is there, the very last minutes may not be.
- Sessions that look like a crash are kept apart from ordinary ones (KEEP_CRASHES on top of KEEP_SESSIONS), so six ordinary logins don't push a crash out of the file.

## Were you at the keyboard

- The game sends you to the login screen after a long time without input. Without care that end looks like a crash (no logout, quit or reload). The recorder notes the last moment you did something: moved, turned the camera, clicked, or opened or used something.
- Things that happen to a character nobody is playing don't count: a fight starting, dying, a Lua error, loading screens, bag changes and loot. Items can change in the backpack with nobody at the keyboard; seven of them 3 minutes before an idle kick once made that kick read as a crash.
- When the game kicks you for being idle, it first closes what was open (a bank, a window), and those closings look like input. So when something marks you active after a long still time, that still time is remembered. If the session then ends at a loading screen within KICK_S seconds, the next start reads it as the timeout.
- Any end without a logout after 19 minutes still is the idle timeout. A save is asked for once a minute, so at the last save asked that is 18 minutes or more (AFK_S).

## How the next start reads the end

- A logout, quit or reload is a clean end. A cancelled logout or quit is not.
- Logout and Quit are post hooks (SecurePostHook): they run after the game's own function, so an error in the recorder can never keep you from logging out. ReloadUI stays a pre hook, because whether addon code still runs after that call is not known.
- If the record holds a loading screen newer than the recorder's last save request, the game wrote the file itself while closing the session in an orderly way. A crash to desktop does not do that: the game sent you out (timeout, disconnect, kick to the login screen).
- The notice says where the record really ends (the newest of the last save asked, the last minute line, the last trail entry).

## Freezes

- "game": no frame for FREEZE_MS. "connection": frames went on, but a busy fight (BUSY_EVENTS a second) sent nothing for QUIET_MS.
- The fight event is registered without a filter on purpose: it counts every fight event, and only while you are in a fight.
- A freeze or a Lua error asks for a save at most every SAVE_GAP_S seconds; an error that repeats every frame once asked for a save every frame.

## What it does not touch

- Nothing of the game is replaced or hooked except the exit calls above. An early version counted created controls per addon by putting its own function in front of the game's create calls; the game then treated every control made that way as made by an addon (champion stars could not be dragged), so that was removed.
