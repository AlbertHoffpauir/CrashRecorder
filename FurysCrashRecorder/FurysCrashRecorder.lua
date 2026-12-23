-- Fury's Crash Recorder (made for my own use, shared as is, not supported; not on ESOUI).
-- A flight recorder: it keeps a small record of what the game was doing and asks the game, about
-- once a minute, to write that record to disk. The game decides when it really writes (it can be
-- minutes later, and nothing tells an addon that it did), so after a crash to desktop the record
-- ends at the game's last write: the slow picture is there, the very last minutes may not be.
-- One saved file for the whole PC (FurysCrashRecorder_SV), read afterwards from outside the game.

local NAME = "FurysCrashRecorder"
local VERSION = "2026.12.23.01"

local KEEP_SESSIONS = 6      -- sessions kept in the file
local KEEP_CRASHES = 5       -- 2026.12.23.01: sessions that look like a crash kept on top of those
local KEEP_SAMPLES = 90      -- one-minute lines kept per session
local KEEP_TRAIL = 60        -- "what happened last" entries kept per session
local KEEP_ERRORS = 15
local SAMPLE_MS = 60 * 1000
local SAVE_MS = 60 * 1000
local JOIN_S = 3             -- the same thing again within this long is counted on one trail line
local ACTIVE_MS = 10 * 1000  -- how often it looks whether you moved or turned the camera
-- 2026.12.19.01: any end without a logout after 19 minutes still is the idle timeout (Albert's rule).
-- A save is asked for once a minute, so at the last one asked that is 18 minutes or more.
local AFK_S = 18 * 60        -- still for this long at the last save: the end is read as an AFK timeout
local KICK_S = 5             -- a loading screen this soon after a long still time ends: the timeout itself

local SV, S                  -- whole file, this session
local minute = { bag = 0, loot = 0 }

------------------------------------------------------------------------------
-- 2026.12.13.01: were you at the keyboard
-- The game sends you to the login screen after a long time without input, and that end looked
-- like a crash in the record (no logout, quit or reload). The recorder now notes the last moment
-- you did something: moved, turned the camera, clicked, or opened or used something. Things
-- that happen to a character nobody is playing (a fight starting, dying, a Lua error) don't count.
------------------------------------------------------------------------------

local PASSIVE = { ["combat start"] = true, ["combat end"] = true, ["died"] = true, ["Lua error"] = true,
    ["in world"] = true, ["loading screen"] = true, ["bag change"] = true, ["loot"] = true }
-- 2026.12.16.01: bag changes and loot are passive too. Items can change in the backpack with nobody
-- at the keyboard, and seven of them 3 minutes before an idle kick made that kick read as a crash.
local lastX, lastY, lastZ, lastHeading

-- 2026.12.15.01: when the game sends you to the login screen for being idle, it closes what was
-- open (a bank, a window) first, and those closings counted as you doing something, so the still
-- time read zero and the end was called a crash. Now, when something marks you active after a
-- long still time, that still time is remembered. If the session then ends at a loading screen
-- within a few seconds, the next start reads it as the timeout.
local function MarkActive(now)
    local still = now - (S.lastActive or S.start)
    if still >= AFK_S then
        S.longStill = still
        S.longStillAt = now
    end
    S.lastActive = now
end

local function Active()
    if S then MarkActive(GetTimeStamp()) end
end

local function LookForMovement()
    local _, x, y, z = GetUnitRawWorldPosition("player")
    local heading = GetPlayerCameraHeading()
    if x ~= lastX or y ~= lastY or z ~= lastZ or heading ~= lastHeading then
        if lastX then Active() end
        lastX, lastY, lastZ, lastHeading = x, y, z, heading
    end
end

------------------------------------------------------------------------------
-- The trail: the last things that happened
------------------------------------------------------------------------------

local function Trail(what, detail)
    if not S then return end
    local now = GetTimeStamp()
    if not PASSIVE[what] then MarkActive(now) end
    local trail = S.trail
    local last = trail[#trail]
    if last and last.what == what and last.detail == detail and now - last.t <= JOIN_S then
        last.n = (last.n or 1) + 1
        last.t = now
        return
    end
    trail[#trail + 1] = { t = now, what = what, detail = detail }
    if #trail > KEEP_TRAIL then table.remove(trail, 1) end
end

-- 2026.12.11.02: the recorder no longer counts created controls and animations per addon. To
-- count them it had put its own function in front of the game's create calls, and the game then
-- treated every control made that way as made by an addon (champion stars could not be dragged).
-- Nothing of the game is replaced or hooked any more, except the three exit calls below.

------------------------------------------------------------------------------
-- The one-minute line
------------------------------------------------------------------------------

local function Sample()
    local samples = S.samples
    samples[#samples + 1] = {
        t = GetTimeStamp(),
        up = math.floor(GetGameTimeSeconds()),
        zone = GetUnitZone("player"),
        combat = IsUnitInCombat("player"),
        fps = math.floor(GetFramerate()),
        ping = GetLatency(),
        luaMB = math.floor(collectgarbage("count") / 102.4) / 10,
        poolMB = math.floor(GetTotalUserAddOnMemoryPoolUsageMB() * 10) / 10,
        bag = minute.bag, loot = minute.loot,
        still = GetTimeStamp() - (S.lastActive or S.start),
    }
    if #samples > KEEP_SAMPLES then table.remove(samples, 1) end
    minute.bag, minute.loot = 0, 0
end

local function Save()
    S.saveAsked = GetTimeStamp()
    S.saveAsks = (S.saveAsks or 0) + 1
    GetAddOnManager():RequestAddOnSavedVariablesPrioritySave(NAME)
end

------------------------------------------------------------------------------
-- /crashrec: is it running
------------------------------------------------------------------------------

local function Slash()
    d(string.format("Crash Recorder %s. This session: %d minute lines, %d trail entries, %d Lua errors. Last moved or clicked %d seconds ago.",
        VERSION, #S.samples, #S.trail, #S.errors, GetTimeStamp() - (S.lastActive or S.start)))
end

------------------------------------------------------------------------------
-- Start
------------------------------------------------------------------------------

local function Listen()
    local EM = EVENT_MANAGER
    EM:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function(_, initial)
        S.ended = nil
        S.loading = nil
        Trail("in world", GetUnitZone("player"))
        Save()
    end)
    EM:RegisterForEvent(NAME, EVENT_PLAYER_DEACTIVATED, function()
        lastX = nil   -- a new place: the first look after the load is not a move
        S.loading = GetTimeStamp()
        Trail("loading screen", GetUnitZone("player"))
    end)
    EM:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat) Trail(inCombat and "combat start" or "combat end") end)
    EM:RegisterForEvent(NAME, EVENT_OPEN_BANK, function(_, bag) Trail("bank open", bag) end)
    EM:RegisterForEvent(NAME, EVENT_CLOSE_BANK, function() Trail("bank closed") end)
    EM:RegisterForEvent(NAME, EVENT_OPEN_GUILD_BANK, function() Trail("guild bank open") end)
    EM:RegisterForEvent(NAME, EVENT_CLOSE_GUILD_BANK, function() Trail("guild bank closed") end)
    EM:RegisterForEvent(NAME, EVENT_GUILD_BANK_ITEMS_READY, function() Trail("guild bank items ready") end)
    EM:RegisterForEvent(NAME, EVENT_GUILD_BANK_ITEM_ADDED, function() Trail("guild bank item added") end)
    EM:RegisterForEvent(NAME, EVENT_GUILD_BANK_ITEM_REMOVED, function() Trail("guild bank item removed") end)
    EM:RegisterForEvent(NAME, EVENT_OPEN_STORE, function() Trail("store open") end)
    EM:RegisterForEvent(NAME, EVENT_CRAFTING_STATION_INTERACT, function(_, craft) Trail("crafting station", craft) end)
    EM:RegisterForEvent(NAME, EVENT_END_CRAFTING_STATION_INTERACT, function() Trail("crafting station closed") end)
    EM:RegisterForEvent(NAME, EVENT_CRAFT_COMPLETED, function(_, craft) Trail("craft completed", craft) end)
    EM:RegisterForEvent(NAME, EVENT_QUEST_COMPLETE, function(_, quest) Trail("quest complete", quest) end)
    EM:RegisterForEvent(NAME, EVENT_INVENTORY_ITEM_DESTROYED, function() Trail("item destroyed") end)
    EM:RegisterForEvent(NAME, EVENT_PLAYER_DEAD, function() Trail("died") end)
    EM:RegisterForEvent(NAME, EVENT_LOOT_RECEIVED, function(_, _, _, _, _, _, mine)
        if mine then
            minute.loot = minute.loot + 1
            Trail("loot")
        end
    end)
    EM:RegisterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function()
        minute.bag = minute.bag + 1
        Trail("bag change")
    end)
    EM:AddFilterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK,
        REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
    EM:RegisterForEvent(NAME, EVENT_LUA_ERROR, function(_, text)
        local errors = S.errors
        if #errors < KEEP_ERRORS then errors[#errors + 1] = { t = GetTimeStamp(), text = string.sub(tostring(text), 1, 400) } end
        Trail("Lua error", string.sub(tostring(text), 1, 80))
        -- 2026.12.21.01: an error that repeats every frame asked for a save every frame.
        local now = GetTimeStamp()
        if now - (S.saveAsked or 0) >= 5 then Save() end
    end)
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", function(scene, _, newState)
        if newState == SCENE_SHOWN then Trail("window", scene:GetName()) end
    end)
    -- A logout, quit or reload is a clean end; anything else that ends a session is not.
    -- 2026.12.23.01: these run after the game's own function (SecurePostHook), so an error here
    -- can never keep you from logging out. ReloadUI stays in front: whether addon code still runs
    -- after that call is not known.
    SecurePostHook("Logout", function() S.ended = "logout" Trail("logout") Save() end)
    SecurePostHook("Quit", function() S.ended = "quit" Trail("quit") Save() end)
    -- 2026.12.21.01: a cancelled logout or quit is no longer a clean end.
    SecurePostHook("CancelLogout", function() if S.ended == "logout" or S.ended == "quit" then S.ended = nil Trail("logout cancelled") Save() end end)
    ZO_PreHook("ReloadUI", function() S.ended = "reload" Trail("reload") end)
    EM:RegisterForEvent(NAME, EVENT_GLOBAL_MOUSE_DOWN, Active)
    EM:RegisterForEvent(NAME, EVENT_NEW_MOVEMENT_IN_UI_MODE, Active)
    EM:RegisterForUpdate(NAME .. "Active", ACTIVE_MS, LookForMovement)
    EM:RegisterForUpdate(NAME .. "Sample", SAMPLE_MS, Sample)
    EM:RegisterForUpdate(NAME .. "Save", SAVE_MS, Save)
end

local function Start()
    FurysCrashRecorder_SV = FurysCrashRecorder_SV or {}
    SV = FurysCrashRecorder_SV
    SV.sessions = SV.sessions or {}
    SV.hooks = nil
    local sessions = SV.sessions
    local before = sessions[#sessions]
    S = {
        start = GetTimeStamp(), version = VERSION,
        account = GetDisplayName(), character = GetUnitName("player"),
        lastActive = GetTimeStamp(),
        up = math.floor(GetGameTimeSeconds()),
        samples = {}, trail = {}, errors = {},
    }
    sessions[#sessions + 1] = S
    -- 2026.12.23.01: a session that looks like a crash is not pushed out by six ordinary logins
    -- any more. The newest KEEP_CRASHES of them stay on top of the newest KEEP_SESSIONS others.
    local crashes, others = 0, 0
    for i = #sessions, 1, -1 do
        local session = sessions[i]
        if session.endGuess == "crash" then
            crashes = crashes + 1
            if crashes > KEEP_CRASHES then table.remove(sessions, i) end
        else
            others = others + 1
            if others > KEEP_SESSIONS then table.remove(sessions, i) end
        end
    end
    Listen()
    SLASH_COMMANDS["/crashrec"] = Slash
    if before and not before.ended then
        S.afterUnclean = true
        -- 2026.12.13.01: crash or AFK timeout, from how long you had been still at its last save.
        -- 2026.12.23.01: says where the record really ends instead of "its last minutes are saved"
        local lastLine = before.samples and before.samples[#before.samples]
        local lastTrail = before.trail and before.trail[#before.trail]
        local endsAt = math.max(before.saveAsked or 0, lastLine and lastLine.t or 0, lastTrail and lastTrail.t or 0, before.start or 0)
        local ends = string.format(" The record ends at %s.", os.date("%H:%M", endsAt))
        local text = "Crash Recorder: the session before this one did not end with a logout, quit or reload." .. ends
        if before.lastActive then
            local still = (before.saveAsked or before.lastActive) - before.lastActive
            if still < 0 then still = 0 end
            -- Ended at a loading screen right after a long still time: the timeout closed things.
            if before.loading and before.longStillAt and before.loading >= before.longStillAt
                and before.loading - before.longStillAt <= KICK_S and before.longStill > still then
                still = before.longStill
            end
            before.stillAtEnd = still
            -- 2026.12.16.01: the record holds a loading screen newer than the recorder's last save
            -- request, so the game wrote the file itself while closing the session in an orderly
            -- way. A crash to desktop does not do that: the game sent you out (timeout, disconnect).
            local orderly = before.loading and before.loading > (before.saveAsked or 0)
            if still >= AFK_S then
                before.endGuess = "afk"
                text = string.format("Crash Recorder: the session before this one ended without a logout, quit or reload, but you had not moved or clicked for %d minutes. That looks like an AFK timeout, not a crash.", math.floor(still / 60))
            elseif orderly then
                before.endGuess = "closed"
                text = "Crash Recorder: the session before this one ended without a logout, quit or reload, but the game closed it in an orderly way. That looks like a disconnect or a kick to the login screen, not a crash."
            else
                before.endGuess = "crash"
                text = "Crash Recorder: the session before this one ended without a logout, quit or reload while you were playing. That looks like a crash." .. ends .. " What happened after that was not written to disk."
            end
        end
        zo_callLater(function() d("|cFFC857" .. text .. "|r") end, 8000)
    end
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    Start()
end)
