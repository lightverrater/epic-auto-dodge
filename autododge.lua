local KEY_BLOCK = 0x46
local PUNCH_RANGE, ITEM_RANGE, SKILL_RANGE, CHARGE_RANGE, THROW_RANGE = 10, 14, 20, 25, 60
local PUNCH_WINDUP, ITEM_WINDUP = 0.205, 0.315
local BLOCK_GAP = 0.02
local PUNCH_LEAD, SKILL_LEAD = 0.1, 0.1
local SKILL_LATE, SKILL_GUESS = 0.4, 0.28
local CHARGE_AT, THROW_RELEASE, THROW_SPEED = 0.7, 0.2, 60
local SWORD_LATEST, SWORD_HOLD, SWORD_REST, SWORD_SKILL, SWORD_LOCK, CHASE_OVER = 0.045, 0.25, 0.95, 0.12, 0.92, 0.5
local SWING = { side = 6, back = -1, sure = 2, wait = 0.075 }
local SWAP = { jump = 8, speed = 150, latest = 0.035, settle = 0.3 }
local SHRINE_SLASHES = 4.2
local PUNCH_LANDS, PUNCH_LOOK, MY_PUNCH = 8.5, 14, 0.25
local CHASE_LANDS, CHASE_REACH, CHASE_AIM = 0.365, 12, 0.6
local PUNCH_AIM, EYE_STARTS = 0.3, 0.045
local COUNTER = { chance = 0.6, alone = 0.35, side = 4, ahead = 1 }
local RISE_SPEED, RISE_OVER, BLOCK_NEAR = 8, 3, 7

if type(_G.AD_STOP) == "function" then pcall(_G.AD_STOP) end

local MEMORY, SAVE_EVERY, KEEP_PEOPLE, RETRY_EVERY = "autododge_learned.json", 10, 40, 6
local saved = {}
pcall(function() saved = isfile(MEMORY) and game:GetService("HttpService"):JSONDecode(readfile(MEMORY)) or {} end)
if type(saved) ~= "table" then saved = {} end
local function remembered(name, defaults)
    local t = _G[name]
    if not t then
        t = {}
        for k, v in pairs(type(saved[name]) == "table" and saved[name] or {}) do
            if type(k) == "string" and (type(v) == "number" or type(v) == "table" and #v > 0) then t[k] = v end
        end
    end
    for k, v in pairs(defaults) do if t[k] == nil then t[k] = v end end
    _G[name] = t
    return t
end

local hitTimes = remembered("AD_HITS", {
    ["Itadori|Crack|late"] = { 0.40 }, ["Itadori|Crack|early"] = { 0.458 }, ["Itadori|Startup|late"] = { 0.485 }, ["Itadori|StanceKick"] = { 0.35 },
    ["Gojo|LapseBlue|late"] = { 0.535 }, ["Gojo|Wind|early"] = { 0.506 }, ["Gojo|Teleport2|early"] = { 0.667 }, ["Hakari|Charge|early"] = { 0.702 },
    ["Hakari|StanceKick"] = { 0.36 }, ["Hakari|ReserveDoors"] = { 0.35 }, ["Hakari|FeverBreakerHold"] = { 0.52 }, ["Sukuna|DismantleHold"] = { 0.37 }, ["Chase"] = { 0.365 }, ["Todo|Break|late"] = { 0.59 }, ["Naoya|Startup|early"] = { 0.376 }, ["Naoya|Startup|free"] = { 0.656 }, ["Todo|Swift Kick"] = { 0.482, 0.486, 0.489, 0.502 },
    ["Todo|Elbow Drop"] = { 0.433, 0.446, 0.451, 0.458 }, ["Todo|Dreams"] = { 0.387 }, ["Todo|->Swing1"] = { 0.24 }, ["Todo|->Swing2"] = { 0.43 }, ["Todo|Start|early"] = { 0.769, 0.771, 0.777, 0.79 },
})
local reach = remembered("AD_REACH", {
    ["Gojo|LapseBlue|late"] = 46, ["Gojo|Wind|early"] = 46, ["Gojo|Teleport2|early"] = 37, ["Hakari|ReserveDoors"] = 26,
    ["Sukuna|DismantleHold"] = 30, ["Sukuna|silent"] = 37, ["Chase"] = 16, ["Todo|Elbow Drop"] = 9, ["Todo|Dreams"] = 17, ["Todo|->Swing1"] = 30, ["Todo|Swift Kick"] = 24, ["Todo|Swag|early"] = 14.5,
})
local skills = {
    times = remembered("AD_SKILLS", {
    ["Charles/Sacrilegious"] = { 0.446, 0.444 }, ["Choso/BloodEdge"] = { 0.162 }, ["Hakari/FeverBreaker"] = { 0.771 },
    ["Hakari/ReserveBalls"] = { 0.497, 0.326, 0.383 }, ["Hakari/RoughEnergy"] = { 0.701, 0.702 }, ["Hakari/ShutterDoors"] = { 0.425 },
    ["Itadori/CrushingBlow"] = { 0.553, 0.448, 0.45, 0.447, 0.465 }, ["Itadori/CursedStrike"] = { 0.491, 0.493, 0.465, 0.492 },
    ["Itadori/Variants/DivergentFist1"] = { 0.399, 0.439, 0.395, 0.408, 0.402, 0.413 }, ["Itadori/Variants/DivergentFist3"] = { 0.401, 0.413 },
    ["Mahito/FocusStrike"] = { 0.388 }, ["Mahito/Soulfire"] = { 0.428 }, ["Mahito/Ultimate2"] = { 0.923 }, ["Nanami/SeveranceKick"] = { 0.304 },
    ["Nanami/Stabilize"] = { 0.293 }, ["Todo/BruteForce"] = { 0.792 }, ["Todo/ElbowDrop"] = { 0.449 }, ["Toji/ISOH/Nirvana"] = { 0.259 },
    ["Toji/ISOH/Rupture"] = { 0.512 }, ["Toji/ISOH/Transcend"] = { 0.313 }, ["Toji/SSK/Crosscut"] = { 0.246, 0.244 },
    ["Toji/SSK/Debilitate"] = { 0.287, 0.279 }, ["Toji/SSK/Flourish"] = { 0.506, 0.502 }, ["Toji/SSK/Pride"] = { 0.803 },
    }),
    dists = remembered("AD_SKILL_DISTS", {
    ["Charles/Sacrilegious"] = { 5, 7.6 }, ["Choso/BloodEdge"] = { 3 }, ["Hakari/FeverBreaker"] = { 6.3 },
    ["Hakari/ReserveBalls"] = { 34.9, 6.6, 15.9 }, ["Hakari/RoughEnergy"] = { 10.4, 5.9 }, ["Hakari/ShutterDoors"] = { 3.9 },
    ["Itadori/CrushingBlow"] = { 11.4, 4.6, 5.1, 3.8, 4.7 }, ["Itadori/CursedStrike"] = { 5, 5, 4.5, 2.7 },
    ["Itadori/Variants/DivergentFist1"] = { 5.8, 3.2, 3.3, 3.5, 5.9, 3.9 }, ["Itadori/Variants/DivergentFist3"] = { 4.3, 4.8 },
    ["Mahito/FocusStrike"] = { 3.3 }, ["Mahito/Soulfire"] = { 5.2 }, ["Mahito/Ultimate2"] = { 17.1 }, ["Nanami/SeveranceKick"] = { 3.8 },
    ["Nanami/Stabilize"] = { 2.9 }, ["Todo/BruteForce"] = { 4.6 }, ["Todo/ElbowDrop"] = { 4.1 }, ["Toji/ISOH/Nirvana"] = { 4 },
    ["Toji/ISOH/Rupture"] = { 21.8 }, ["Toji/ISOH/Transcend"] = { 5.9 }, ["Toji/SSK/Crosscut"] = { 4.4, 3.9 }, ["Toji/SSK/Debilitate"] = { 4.6, 3.3 },
    ["Toji/SSK/Flourish"] = { 5.4, 5.5 }, ["Toji/SSK/Pride"] = { 7.6 },
    }),
    quiet = remembered("AD_QUIET", {}),
    alias = { ["Todo/SwiftKick"] = "Todo|Swift Kick", ["Todo/ElbowDrop"] = "Todo|Elbow Drop", ["Todo/Dreams"] = "Todo|Dreams", ["Todo/ClimaxJump"] = "Todo|Climax Jumping",
        ["Todo/IdolDebut"] = "Todo|Swag|early", ["Todo/BruteForce"] = "Todo|Start|early", ["Todo/PebbleThrow"] = "Todo|Break|late",
        ["Naoya/Bleedout"] = "Naoya|Startup|early", ["Naoya/CursoryImpact"] = "Naoya|Startup|free" },
    ignore = { "Melee", "Chase", "^Misc/", "^Kogane/", "Idle", "Stance/", "Equip", "Victim", "Hit", "Target", "Taunt", "Emote", "DomainWarn", "Dodge", "Arms", "Clap/", "SlidePose", "Stun$" },
    people = {}, names = {}, tries = 0, nextTry = 0, nextScan = 0, scanned = 0,
}
local punchReach = remembered("AD_PUNCH", { ["Sukuna"] = 22.5 })
local windups = remembered("AD_PUNCH_TIMES", {})
local outcomes = remembered("AD_OUTCOMES", {})
local lead = math.max(0.02, math.min(0.12, _G.AD_BLOCK_LEAD or tonumber(saved.lead) or 0.078))
local eyeLead = math.max(0.085, math.min(0.14, _G.AD_EYE_LEAD or tonumber(saved.eyeLead) or PUNCH_LEAD))
local swordLead = math.max(0.07, math.min(0.12, _G.AD_SWORD_LEAD or tonumber(saved.swordLead) or 0.085))
local swordReach = math.max(8.5, math.min(12, _G.AD_SWORD_REACH or tonumber(saved.swordReach) or 10.2))
local dirty, savedAt, skips = false, 0, {}
local NO_COUNTER = { ["Hakari|StanceKick"] = true }
local MARKERS = { "ReserveDoors", "FeverBreakerHold", "DismantleHold" }
local NOISE = { Water = true, Dash = true, Feint = true, Fist = true, Swing = true, BodyPosition = true, GrabWeld = true,
    RootAttachment = true, RootJoint = true, AlignPosition = true, Roll = true, Parkour = true, Impact = true, Break = true }

local NOT_CUES = { Fist = true, Dash = true, Dodge = true, Feint = true, Water = true, Roll = true, Parkour = true, Impact = true, Break = true, Gain = true, Music = true,
    Chase = true, GrabWeld = true, BodyPosition = true, AlignPosition = true, RootAttachment = true, RootJoint = true, RotationNPC = true }

local lp = game:GetService("Players").LocalPlayer
local SAVED = { counter = "AD_EYE", dodge = "AD_ENABLED", sword = "AD_SWORD" }
local NAMES = { counter = "auto counter", dodge = "perfect block", sword = "Lucky Coward auto dodge" }
local OWNER = { counter = "Charles", dodge = "Charles", sword = "Haruta" }
local TITLES = { Charles = "Aspiring Mangaka", Haruta = "Lucky Coward" }
local on, playing = { counter = false, dodge = false, sword = false }, nil
local count = { dodged = 0, blocked = 0, caught = 0, hit = 0 }
local now, me, myRoot, myInfo, myPos, health
local running, focused, conn, lastErr, lastHealth = true, true, nil, nil, nil
local hurtNow, caughtNow, wasCountering, wasSafe, myBleeds, inDomain = false, false, false, false, 0, false
local holding, releaseAt = false, 0
local guarding, guardNext = false, 0
local press, swordTry, eye, whiffAt, lockedAt
local swordSide, farMiss = SWING.side, {}
local own = { early = 0.15, blockUp = 0.12, thrown = 0.045 }
local lateHits = 0
local HABIT, HABIT_PROOF, HABIT_STEP, PUNISH, PUNISH_STEP = { 2.4, -0.9, -0.5, -0.6, -0.7 }, 0.5, 0.5, 0.54, 0.15
local habits = _G.AD_HABITS
if not habits then
    habits = {}
    for name, w in pairs(type(saved.AD_HABITS) == "table" and saved.AD_HABITS or {}) do
        local good = type(w) == "table"
        for _, k in ipairs({ "first", "next", "all", "proof", "punish", "seen" }) do good = good and type(w[k]) == "number" end
        if good then habits[name] = w end
    end
end
_G.AD_HABITS = habits
local marks, newMark = {}, nil
local myPunchAt, myM1, frameTime, lastStep = nil, nil, 0.016, nil
local eyeKey, eyeKeyUp, eyeNext = nil, nil, 0
local unstickUntil = nil
local shrineAt, shrineSeen, slashes, slashDamage, noBlockAt = nil, nil, 0, 0, nil
local state, bullets, down = {}, {}, {}
local menu = {}

local function log(s, ...) print("[dodge] " .. string.format(s, ...)) end
local function has(x, name) return x ~= nil and x:FindFirstChild(name) ~= nil end
local function refresh() pcall(menu.refresh) end
local function release()
    if holding or guarding then keyrelease(KEY_BLOCK) end
    if guarding then guardNext = tick() + 0.05 end
    holding, guarding = false, false
end
local function releaseEye()
    if eyeKeyUp then keyrelease(eyeKey) eyeKeyUp = nil end
end
local function unstick()
    if not holding and not guarding and iskeypressed(KEY_BLOCK) then keyrelease(KEY_BLOCK) log("let go of a stuck F") end
    if eyeKey and not eyeKeyUp and iskeypressed(eyeKey) then keyrelease(eyeKey) end
end
local function flip(id)
    on[id] = not on[id]
    if OWNER[id] == playing then _G[SAVED[id]] = on[id] end
    if id ~= "counter" and not on[id] then release() end
    log("%s %s", NAMES[id], on[id] and "on" or "off")
    refresh()
end

local function pickFor(moveset)
    if not moveset or moveset == playing then return end
    playing = moveset
    release()
    local names = {}
    for _, id in ipairs({ "counter", "dodge", "sword" }) do
        on[id] = OWNER[id] == moveset and _G[SAVED[id]] ~= false
        if on[id] then names[#names + 1] = NAMES[id] end
    end
    log("playing %s: %s", TITLES[moveset] or moveset, #names > 0 and table.concat(names, " and ") .. " on" or TITLES[moveset] and "left off, the way you set it" or "nothing for this character")
    refresh()
end

do
    local FILE, W, H, BIND_Y, BIND_H = "autododge_config.json", 272, 434, 220, 28
    local BINDS = { { "counter", "Auto counter", 0x24 }, { "dodge", "Perfect block", 0x23 }, { "sword", "Auto dodge", 0x22 }, { "hide", "Hide menu", 0x2D }, { "unload", "Unload", 0x2E } }
    local KEY_NAMES = { [0x23] = "End", [0x24] = "Home", [0x2E] = "Delete", [0x2D] = "Insert", [0x21] = "PgUp", [0x22] = "PgDn", [0xA1] = "RShift", [0xA3] = "RCtrl", [0xC0] = "`" }
    for c in ("56789BCHIJKLMNOPTUVXYZ"):gmatch(".") do KEY_NAMES[c:byte()] = c end
    for i = 1, 8 do KEY_NAMES[0x6F + i] = "F" .. i end

    local cfg = { x = 24, y = 220 }
    local function defaultKeys() for _, b in ipairs(BINDS) do cfg[b[1]] = b[3] end end
    local function taken(id, k)
        for _, b in ipairs(BINDS) do if b[1] ~= id and cfg[b[1]] == k then return true end end
    end
    defaultKeys()
    pcall(function()
        if not isfile(FILE) then return end
        local saved = game:GetService("HttpService"):JSONDecode(readfile(FILE))
        for _, b in ipairs(BINDS) do if KEY_NAMES[saved[b[1]]] then cfg[b[1]] = saved[b[1]] end end
        cfg.x, cfg.y = tonumber(saved.x) or cfg.x, tonumber(saved.y) or cfg.y
    end)
    for _, b in ipairs(BINDS) do if taken(b[1], cfg[b[1]]) then defaultKeys() break end end
    pcall(function()
        local v = workspace.CurrentCamera.ViewportSize
        cfg.x, cfg.y = math.max(0, math.min(cfg.x, v.X - W)), math.max(0, math.min(cfg.y, v.Y - H))
    end)
    local function save() pcall(function() writefile(FILE, game:GetService("HttpService"):JSONEncode(cfg)) end) end

    local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
    local BLACK, BORDER, CARD, TRACK = rgb(10, 10, 12), rgb(42, 42, 48), rgb(20, 20, 24), rgb(44, 44, 50)
    local TEXT, DIM, WHITE, GOOD, BAD = rgb(240, 240, 244), rgb(130, 130, 140), rgb(255, 255, 255), rgb(110, 230, 150), rgb(240, 95, 95)
    local items = {}
    local function place(item) item[1].Position = Vector2.new(cfg.x + item[2], cfg.y + item[3]) end
    local function make(kind, x, y, props)
        local item = { Drawing.new(kind), x, y }
        for k, v in pairs(props) do pcall(function() item[1][k] = v end) end
        place(item)
        items[#items + 1] = item
        return item
    end
    local function box(x, y, w, h, color, round, z)
        return make("Square", x, y, { Size = Vector2.new(w, h), Color = color, Filled = true, Rounding = round or 0, ZIndex = z or 2 })
    end
    local function text(x, y, str, size, color, center, bold)
        return make("Text", x, y, { Text = str, Size = size, Color = color, Center = center or false, Outline = false, Font = bold and 2 or 1, ZIndex = 5 })
    end
    local function circle(x, y, r, color, z)
        return make("Circle", x, y, { Radius = r, Color = color, Filled = true, NumSides = 32, Thickness = 1, ZIndex = z or 4 })
    end

    box(-1, -1, W + 2, H + 2, BORDER, 11, 0)
    box(0, 0, W, H, BLACK, 10, 1)
    text(12, 5, "lightverrater", 9, DIM)
    local dot = circle(20, 32, 4, GOOD)
    text(32, 24, "AUTO DODGE", 15, TEXT, false, true)
    local onText = text(W - 32, 25, "ON", 13, GOOD, true, true)
    for _, y in ipairs({ 51, 138, 194 }) do box(16, y, W - 32, 1, BORDER) end
    local titles = { Charles = text(16, 62, "ASPIRING MANGAKA", 11, DIM), Haruta = text(16, 146, "LUCKY COWARD", 11, DIM) }
    local switches = { { "counter", "Auto counter", 80 }, { "dodge", "Perfect block", 108 }, { "sword", "Auto dodge", 164 } }
    for _, s in ipairs(switches) do
        text(16, s[3] + 2, s[2], 14, TEXT)
        s.track, s.knob = box(W - 52, s[3], 36, 20, WHITE, 10, 3), circle(W - 26, s[3] + 10, 7, BLACK)
    end
    text(16, 202, "KEYBINDS", 11, DIM)
    for i, b in ipairs(BINDS) do
        local y = BIND_Y + (i - 1) * BIND_H
        text(16, y + 3, b[2], 14, TEXT)
        box(W - 76, y, 60, 22, CARD, 5, 3)
        b.text = text(W - 46, y + 4, "", 13, TEXT, true, true)
    end
    local stats = {}
    for i, name in ipairs({ "dodged", "blocked", "caught", "hit" }) do
        local x = 16 + (i - 1) * 61
        box(x, 368, 57, 50, CARD, 6, 2)
        stats[name] = text(x + 28, 376, "0", 17, TEXT, true, true)
        text(x + 28, 398, name:upper(), 10, DIM, true)
    end
    local cursor = circle(0, 0, 3, GOOD, 9)
    items[#items] = nil
    cursor[1].Visible = false

    local binding, inUse, wasDown = nil, false, {}
    function menu.refresh()
        local any = on.counter or on.dodge or on.sword
        dot[1].Color, onText[1].Color, onText[1].Text = any and GOOD or BAD, any and GOOD or BAD, any and "ON" or "OFF"
        for _, s in ipairs(switches) do
            local lit = on[s[1]]
            s.track[1].Color, s.knob[1].Color, s.knob[2] = lit and WHITE or TRACK, lit and BLACK or DIM, lit and W - 26 or W - 42
            place(s.knob)
        end
        for _, b in ipairs(BINDS) do
            local waiting = binding == b[1]
            b.text[1].Text, b.text[1].Color = waiting and (inUse and "in use" or "press...") or KEY_NAMES[cfg[b[1]]], waiting and GOOD or TEXT
        end
        for name, item in pairs(stats) do item[1].Text = tostring(count[name]) end
    end

    local visible, shown, lastFade, nextTitle = true, 0, tick(), 0
    local solid = items[1][1].Transparency == 1 and 1 or 0
    local function fade(a)
        shown = a
        for _, item in ipairs(items) do
            item[1].Transparency = (1 - solid) + (2 * solid - 1) * a * a * (3 - 2 * a)
            item[1].Visible = a > 0
        end
    end
    fade(0)
    menu.refresh()

    local function readBinding(front)
        for k in pairs(KEY_NAMES) do
            local d = front and iskeypressed(k)
            if d and not wasDown[k] then
                inUse = taken(binding, k) == true
                if not inUse then
                    cfg[binding], binding, down[k] = k, nil, true
                    save()
                end
                menu.refresh()
                if not binding then return end
            end
            wasDown[k] = d
        end
    end

    local mouse, mouseWas, drag, grabX, grabY = lp:GetMouse(), true, false, 0, 0
    local function clicked(x, y)
        local row = math.floor((y - BIND_Y + 3) / BIND_H) + 1
        if binding then binding = nil
        elseif y <= 50 then drag, grabX, grabY = true, x, y
        elseif x >= W - 80 and x <= W - 12 and BINDS[row] then
            binding, inUse = BINDS[row][1], false
            for k in pairs(KEY_NAMES) do wasDown[k] = iskeypressed(k) end
        else
            for _, s in ipairs(switches) do if y >= s[3] - 3 and y <= s[3] + 23 then flip(s[1]) end end
        end
        menu.refresh()
    end

    function menu.step(t, front)
        local target, move = visible and 1 or 0, math.min(t - lastFade, 0.05) / 0.2
        lastFade = t
        if shown ~= target then fade(math.max(0, math.min(1, shown + (visible and move or -move)))) end
        if t >= nextTitle then
            nextTitle = t + 0.25
            local playing = lp.Character and lp.Character:GetAttribute("Moveset")
            for moveset, title in pairs(titles) do title[1].Color = moveset == playing and GOOD or DIM end
        end
        if binding then readBinding(front) end
        local ax, ay = mouse.X, mouse.Y
        if not visible or type(ax) ~= "number" or type(ay) ~= "number" then return end
        local x, y = ax - cfg.x, ay - cfg.y
        local inside = x >= 0 and x <= W and y >= 0 and y <= H
        local over = front and (drag or inside)
        cursor[1].Visible = over
        if over then cursor[1].Position = Vector2.new(ax, ay) end
        local click = front and ismouse1pressed() == true
        if click and not mouseWas and (inside or binding) then clicked(x, y) end
        if click and drag then
            if ax - grabX ~= cfg.x or ay - grabY ~= cfg.y then
                cfg.x, cfg.y = math.max(0, ax - grabX), math.max(0, ay - grabY)
                for _, item in ipairs(items) do place(item) end
            end
        elseif drag then
            drag = false
            save()
        end
        mouseWas = click
    end

    function menu.pressed(id)
        if binding then return false end
        local k = cfg[id]
        local d = iskeypressed(k)
        local fresh = d and not down[k]
        down[k] = d
        return fresh
    end
    function menu.toggle() visible, drag, cursor[1].Visible = not visible, false, false end
    function menu.remove()
        items[#items + 1] = cursor
        for _, item in ipairs(items) do pcall(function() item[1]:Remove() end) end
    end
    _G.AD_MENU = function() return #items, shown end
end

local function sorted(t)
    local s = { table.unpack(t) }
    table.sort(s)
    return s
end
local function learn(list, key, v, max)
    local t = list[key] or {}
    list[key] = t
    t[#t + 1] = v
    if #t > max then table.remove(t, 1) end
    dirty = true
end
local function saveMemory()
    if not dirty then return end
    dirty, savedAt = false, tick()
    pcall(function()
        local names, known = {}, {}
        for name in pairs(habits) do names[#names + 1] = name end
        table.sort(names, function(a, b) return (habits[a].seen or 0) > (habits[b].seen or 0) end)
        for n = 1, math.min(#names, KEEP_PEOPLE) do known[names[n]] = habits[names[n]] end
        writefile(MEMORY, game:GetService("HttpService"):JSONEncode({ AD_HABITS = known, AD_HITS = hitTimes, AD_REACH = reach, AD_PUNCH = punchReach,
            AD_PUNCH_TIMES = windups, AD_OUTCOMES = outcomes, AD_SKILLS = skills.times, AD_SKILL_DISTS = skills.dists, AD_QUIET = skills.quiet, lead = lead, eyeLead = eyeLead, swordLead = swordLead, swordReach = swordReach }))
    end)
end
local function beatsCounter(key)
    local fails, through = 0, 0
    for i = #(outcomes[key] or {}), 1, -1 do
        local r = outcomes[key][i]
        if r == "caught" then break end
        fails = fails + 1
        if r == "through" then through = through + 1 end
    end
    return fails >= 3 or through >= 2
end
local function worthCountering(s, key, began)
    if s.judged ~= began then
        s.judged, s.worth = began, true
        if beatsCounter(key) then
            skips[key] = (skips[key] or 0) + 1
            s.worth = skips[key] % RETRY_EVERY == 0
            log(s.worth and "testing %s again" or "ignoring %s: it keeps failing", key)
        end
    end
    return s.worth
end
function skills.word(a) return memory_read("uintptr_t", a) end
function skills.pointer(v) return type(v) == "number" and v > 0x10000 and v < 0x800000000000 and v % 8 == 0 end
function skills.asset(p)
    local text = skills.pointer(p) and memory_read("string", p)
    return type(text) == "string" and text:match("^%a[%w:/%.%?=]-(%d%d%d%d%d+)") or nil
end
function skills.list(animator, at)
    local head, size = skills.word(animator + at), memory_read("int", animator + at + 8)
    local found = {}
    if not skills.pointer(head) or type(size) ~= "number" or size < 1 or size > 40 then return found end
    local node = skills.word(head)
    for _ = 1, size do
        if not skills.pointer(node) or node == head then break end
        found[#found + 1] = skills.asset(skills.word(node + 0x18))
        node = skills.word(node)
    end
    return found
end
function skills.load()
    local all, idAt = game:GetService("ReplicatedStorage"):FindFirstChild("Animations"), nil
    if not all then return false end
    local names, n = {}, 0
    for _, a in ipairs(all:GetDescendants()) do
        if a.ClassName == "Animation" then
            if not idAt then
                for o = 0x80, 0x140, 8 do if not idAt and skills.asset(skills.word(a.Address + o)) then idAt = o end end
                if not idAt then return false end
            end
            local id = skills.asset(skills.word(a.Address + idAt))
            if id then
                local name, up = a.Name, a.Parent
                while up and up.Address ~= all.Address do name, up = up.Name .. "/" .. name, up.Parent end
                for _, bad in ipairs(skills.ignore) do if name and name:find(bad) then name = false end end
                if names[id] == nil or name == false then names[id] = name n = n + 1 end
            end
        end
    end
    skills.names = names
    return n > 100
end
function skills.start()
    if skills.at or skills.off or now < skills.nextTry then return skills.at ~= nil end
    skills.nextTry, skills.tries = now + 2, skills.tries + 1
    local ok, found = pcall(function()
        if not skills.loaded then skills.loaded = skills.load() end
        local mine = skills.loaded and me:FindFirstChild("Humanoid"):FindFirstChildOfClass("Animator")
        if not mine then return nil end
        if #skills.list(mine.Address, 0x618) > 0 then return 0x618 end
        for o = 0x400, 0xB00, 8 do if #skills.list(mine.Address, o) > 0 then return o end end
    end)
    if ok and found then
        skills.at = found
        log("reading skill names: every character is covered")
    elseif skills.tries >= 5 then
        skills.off = true
        log("can't read skill names here: going by sounds instead")
    end
    return skills.at ~= nil
end
function skills.time(name)
    local t = name and skills.times[name]
    if not t then return nil end
    if #t == 1 then return t[1] end
    local s, from, most = sorted(t), 1, 0
    for i = 1, #s do
        local n = 0
        for j = i, #s do if s[j] <= s[i] + 0.07 then n = n + 1 end end
        if n > most then from, most = i, n end
    end
    return most >= 2 and most >= #s * 0.4 and s[from + math.floor((most - 1) / 3)] or nil
end
function skills.reach(name)
    local d = name and skills.dists[name]
    if not d or #d < 3 then return nil end
    local s = sorted(d)
    return math.max(10, math.min(60, s[#s - 1] + 6))
end
function skills.harmless(name) return not skills.times[name] and (skills.quiet[name] or 0) >= 8 end
function skills.finish(p)
    local use = p.use
    p.use = nil
    if use and use.near and not use.hit then
        skills.quiet[use.name] = (skills.quiet[use.name] or 0) + 1
        dirty = true
        if skills.harmless(use.name) then log("   %s never hits anyone: leaving it alone", use.name) end
    end
end
function skills.damaged(victim)
    local to, only, crowd = victim.root.Position, nil, 0
    for _, p in pairs(skills.people) do
        if p ~= victim then
            local delta = to - p.root.Position
            local dist = delta.Magnitude
            if dist < 11 and p.info and has(p.info, "InSkill") and has(p.info, "NoSprint") then crowd = crowd + 1 end
            local use = p.use
            if use and dist <= 45 and now - use.at > 0.1 and now - use.at < 1.5 and (dist < 8 or p.root.CFrame.LookVector:Dot(delta / dist) > 0.2) then
                crowd, only = crowd + 1, { use = use, dist = dist }
                use.near = false
            end
        end
    end
    if not only or crowd > 1 or only.use.hit then return end
    local use, age = only.use, now - only.use.at
    use.hit = true
    if skills.quiet[use.name] then skills.quiet[use.name] = 0 end
    if age > 0.95 then return end
    local before = skills.time(use.name)
    learn(skills.times, use.name, age, 9)
    if not before or math.abs(age - before) < 0.08 then learn(skills.dists, use.name, only.dist, 9) end
    if not before then log("   learned %s from a fight: lands after %.0fms", use.name, age * 1000) end
end
function skills.watch()
    if not skills.start() then return end
    if now >= skills.nextScan then
        skills.nextScan, skills.scanned = now + 0.5, now
        local live = {}
        for _, c in ipairs(workspace.Characters:GetChildren()) do
            local hum, root = c:FindFirstChild("Humanoid"), c:FindFirstChild("HumanoidRootPart")
            local animator = hum and root and hum:FindFirstChildOfClass("Animator")
            if animator then
                local p = skills.people[c.Address]
                if not p or p.animator ~= animator.Address then p = { playing = {} } end
                p.hum, p.root, p.info, p.animator = hum, root, c:FindFirstChild("Info"), animator.Address
                live[c.Address] = p
            end
        end
        skills.people = live
    end
    for _, p in pairs(skills.people) do
        local playing = {}
        for _, id in ipairs(skills.list(p.animator, skills.at)) do
            local name = skills.names[id]
            if name then
                playing[name] = true
                if p.seen and not p.playing[name] then
                    skills.finish(p)
                    p.name, p.nameAt = name, now
                    p.use = { name = name, at = now }
                    for _, o in pairs(skills.people) do
                        if o ~= p and not p.use.near then
                            local delta = o.root.Position - p.root.Position
                            local dist = delta.Magnitude
                            p.use.near = dist > 0.1 and dist < 10 and p.root.CFrame.LookVector:Dot(delta / dist) > 0.5
                        end
                    end
                end
            end
        end
        p.playing, p.seen = playing, true
        if p.use and now - p.use.at > 1.6 then skills.finish(p) end
    end
    for _, p in pairs(skills.people) do
        local hp = p.hum.Health
        if p.health and hp < p.health - 0.8 then skills.damaged(p) end
        p.health = hp
    end
end
function skills.flag(c, info)
    local p, real = skills.people[c.Address], info:FindFirstChild("InSkill")
    if real then
        if p then p.flagAt = now end
        if not p and skills.at then skills.nextScan = math.min(skills.nextScan, skills.scanned + 0.2) end
        return real
    end
    if p and p.flagAt and p.nameAt and p.flagAt >= p.nameAt - 0.06 then return nil end
    local lands = p and p.name and p.playing[p.name] and skills.time(p.name)
    if not lands or now - p.nameAt > lands + 0.1 or has(info, "Emote") or has(info, "Stun") or has(info, "Knockback") then return nil end
    return { Address = "named" .. p.nameAt, Value = true }
end

local function learnHit(sig, v)
    if sig:find("/", 1, true) then return end
    if v < 0.05 or v > 0.9 then return end
    learn(hitTimes, sig, v, 5)
    log("   %s lands after %.0fms", sig, v * 1000)
end
local function windupFor(moveset)
    local t = windups[moveset]
    if not t or #t < 3 then return moveset:find("^item:") and ITEM_WINDUP or PUNCH_WINDUP end
    return sorted(t)[math.ceil(#t / 2)]
end

local function hitTimeFor(sig)
    if skills.times[sig] then return skills.time(sig) end
    local t = sig and hitTimes[sig]
    if not t or #t < (sig:find("|silent", 1, true) and 3 or 1) then return nil end
    return sorted(t)[#t >= 4 and 2 or 1]
end

local function steadyHit(sig)
    if skills.times[sig] then return skills.time(sig) end
    local t = sig and sig ~= "Chase" and not sig:find("|silent", 1, true) and hitTimes[sig]
    if not t or #t == 0 then return nil end
    local s, n = sorted(t), 0
    for _, v in ipairs(s) do if v < s[1] + 0.06 then n = n + 1 end end
    return s[math.ceil(n / 2)]
end

local function reachOf(sig) return sig and (reach[sig] or skills.reach(sig)) or SKILL_RANGE end
local function punchRange(form) return punchReach[form] or PUNCH_RANGE end
local function formOf(c)
    return has(c:FindFirstChild("Moveset"), "Dismantle") and "Sukuna" or c:GetAttribute("Moveset") or "none"
end
local function itemName(c)
    local names, assets = {}, c:FindFirstChild("SetAssets")
    for _, k in ipairs(assets and assets:GetChildren() or {}) do names[#names + 1] = k.Name end
    table.sort(names)
    return "item:" .. table.concat(names, "+")
end
local function enemyRoot(c)
    if c.Name == lp.Name then return nil end
    local owner = c.Name == "HarutaSwordNPC" and c:FindFirstChild("Owner")
    if owner and owner.Value and owner.Value.Name == lp.Name then return nil end
    return c:FindFirstChild("HumanoidRootPart")
end

local function threatens(root, range, near)
    local delta = myPos - root.Position
    local dist = delta.Magnitude
    if dist > range then return false, dist end
    if dist > (near or 12) then
        local ok, dot = pcall(function() return root.CFrame.LookVector:Dot(delta / dist) end)
        if ok and type(dot) == "number" and dot < (dist > 12 and 0.4 or 0) then return false, dist end
    end
    return true, dist
end

local function stuck(forEye)
    if (me:GetAttribute("Ragdoll") or 0) > 0 or has(myInfo, "Stun") or has(myInfo, "Knockback") then return true end
    return has(myInfo, "InSkill") and not (forEye and has(myInfo, "NoSprint"))
end

local function steadyCue(key)
    if skills.times[key] then return skills.time(key) end
    local t = hitTimes[key]
    if not t or #t == 0 then return nil end
    local s, near = sorted(t), 0
    local mid = s[math.ceil(#s / 2)]
    for _, v in ipairs(s) do if math.abs(v - mid) < 0.06 then near = near + 1 end end
    return near >= #s * 0.6 and mid >= 0.13 and mid or nil
end
local function listen(s, root, who, dist)
    local present = {}
    for _, k in ipairs(root:GetChildren()) do
        local a, n = k.Address, k.Name
        present[a] = true
        if not s.heard[a] and not NOT_CUES[n] and not (n:find("Force$") or n:find("Hit") or n:find("^Ragdoll") or n:find("^Block")) then
            n = n:gsub("%d+$", "")
            local early = now - s.began < 0.05
            if n ~= "" then
                s.first = s.first or (early and n or "-")
                s.heardCount[n] = (s.heardCount[n] or 0) + 1
                if not early then
                    local key = who .. "|" .. s.first .. ">" .. n .. s.heardCount[n]
                    s.cues[#s.cues + 1] = { key, now }
                    if not s.pressed and not s.swUsed and steadyCue(key) and (s.cued or not steadyCue(s.sig) or s.sig == "Todo|Dreams" and dist > reachOf(s.sig)) then
                        s.skillAt, s.sig, s.skillDist, s.cued = now, key, dist, true
                        s.due, s.dueDist, s.told, s.fUsed = nil, nil, nil, nil
                    end
                end
            end
        end
    end
    s.heard = present
end
local function learnCues(s)
    if s.cuesDone then return end
    s.cuesDone = true
    for _, cue in ipairs(s.cues) do
        local v = now - cue[2]
        if v > 0.1 and v < 0.9 and cue[1] ~= s.sig then
            if not hitTimes[cue[1]] then log("   learned a warning sound: %s, %.0fms before it lands", cue[1], v * 1000) end
            learn(hitTimes, cue[1], v, 5)
        end
    end
end
local function trackSkill(c, root, info, flag, s, dist)
    if has(info, "Emote") then flag = nil end
    if not flag then s.known = true end
    local clapping = has(info, "ClapHold") or has(info, "TodoClap")
    if s.clap and flag and not clapping then s.clap, s.skillAt = nil, nil end
    if flag and s.known then
        local punch = has(info, "NoSprint")
        s.flagSeen = now
        if not s.skillAt or s.isSkill == punch then
            s.skillAt, s.isSkill, s.skillDist, s.itemUse = now, not punch, dist, has(info, "Item")
            s.sig, s.due, s.dueDist, s.stance, s.kick, s.told, s.pressed, s.fUsed, s.hitMe = nil, nil, nil, nil, nil, nil, nil, nil, nil
            s.named, s.harmless = nil, nil
            s.began, s.heard, s.heardCount, s.cues, s.first, s.cued, s.cuesDone = now, s.sounds or {}, {}, {}, nil, false, false
        end
    elseif s.skillAt and (not s.isSkill or now - s.flagSeen > 0.08) then
        s.skillAt = nil
    end
    if not s.skillAt then
        s.sounds = {}
        for _, k in ipairs(root:GetChildren()) do s.sounds[k.Address] = true end
        return false
    end
    if not s.isSkill then return false end
    if clapping then s.clap, s.sig, s.due, s.dueDist = true, nil, nil, nil end
    if s.clap then return false end

    local age, who = now - s.skillAt, s.itemUse and "item" or formOf(c)
    if has(info, "DomainData") then
        if who == "Sukuna" and s.castAt ~= s.skillAt then
            s.castAt, shrineAt = s.skillAt, s.skillAt
            log("Malevolent Shrine cast from %.0f studs", dist)
        end
        s.due = nil
        return false
    end

    if s.sig ~= "Chase" and not s.itemUse then
        listen(s, root, who, dist)
        age = now - s.skillAt
    end
    if age < 0.15 and not s.kick and not s.cued and has(info, "Counter") then s.stance = true end
    if s.stance and not s.cued then
        if not flag or has(info, "Counter") then return false end
        s.stance, s.kick, s.skillAt, s.sig, s.due, s.dueDist = nil, true, now, who .. "|StanceKick", nil, nil
        age = 0
    end
    local known = not s.kick and not s.itemUse and skills.people[c.Address]
    if known and known.name and known.nameAt >= s.began - 0.06 and s.named ~= known.nameAt then
        s.named, s.harmless = known.nameAt, skills.harmless(known.name)
        local sig = skills.alias[known.name] or skills.time(known.name) and known.name
        if sig and not s.pressed and s.sig ~= "Chase" then
            s.skillAt, s.sig, s.skillDist, s.cued = known.nameAt, sig, dist, false
            s.due, s.dueDist, s.told, s.fUsed = nil, nil, nil, nil
            age = now - s.skillAt
        end
    end
    if s.harmless then return false end
    for _, m in ipairs(MARKERS) do
        if not s.sig and has(info, m) then s.sig = who .. "|" .. m end
    end
    if who == "Todo" and not s.sig and age < 0.07 and has(info, "ItadoriCancel") then
        for _, k in ipairs(root:GetChildren()) do
            if k.Name == "Dash" and not (s.sounds and s.sounds[k.Address]) then s.sig = "Todo|Swift Kick" end
        end
    end
    if not s.sig and age < 0.25 then
        for _, k in ipairs(root:GetChildren()) do
            local n = k.Name
            if not (s.sounds and s.sounds[k.Address]) and (not NOISE[n] or n == "Break" and who == "Todo" and has(info, "ItadoriCancel")) and not (n:find("Force$") or n:find("^Hit") or n:find("^Ragdoll") or n:find("^Block")) then
                s.sig = n == "Chase" and n or who .. "|" .. n .. "|" .. (age < 0.07 and "early" or "late")
                if s.sig == "Naoya|Startup|early" and not has(info, "Stun") then s.sig = "Naoya|Startup|free" end
                break
            end
        end
    end
    if not s.sig and age >= SKILL_GUESS then
        s.sig = who .. "|" .. (who ~= "Todo" and "silent" or has(info, "ItadoriCancel") and "Elbow Drop" or has(info, "NoLock") and "Climax Jumping" or "Dreams")
    end
    local hit = hitTimeFor(s.sig)

    if not hit and (s.itemUse or has(info, "ItadoriCancel") or s.sig == "Todo|Climax Jumping") then return false end
    s.due = hit and math.max(0, hit - (me:GetAttribute("Moveset") == "Haruta" and SWORD_SKILL or SKILL_LEAD) - math.max(0, frameTime - 0.02)) or SKILL_GUESS
    if age >= s.due and not s.dueDist then s.dueDist = dist end
    return flag ~= nil and not has(info, "Knockback") and age >= s.due and age < s.due + SKILL_LATE
end

local function bodyOf(b)
    if b.Position then return b end
    for _, k in ipairs(b:GetDescendants()) do if k.Position and k.CFrame then return k end end
end
local function incoming()
    local folder = workspace:FindFirstChild("Bullets")
    local list = folder and folder:GetChildren() or {}
    if #list == 0 then bullets = {} end
    for _, b in ipairs(list) do
        local st = bullets[b.Address]
        local ok, eta, dist, miss = pcall(function()
            local body = st and st.body or bodyOf(b)
            if not body then return nil end
            local pos, speed, dir = body.Position, b:GetAttribute("Speed"), nil
            if type(speed) == "number" and speed >= 20 then dir = body.CFrame.LookVector
            elseif st and now - st.t > 0.01 then
                local moved = pos - st.p
                if moved.Magnitude > 0.3 then st.dir, st.speed = moved / moved.Magnitude, moved.Magnitude / (now - st.t) end
                st.p, st.t, dir, speed = pos, now, st.dir, st.speed
            end
            if not st then bullets[b.Address] = { p = pos, t = now, body = body } end
            if not dir or speed < 20 then return nil end
            local delta = myPos - pos
            local along = delta:Dot(dir)
            return along / speed, delta.Magnitude, math.sqrt(math.max(0, delta.Magnitude ^ 2 - along ^ 2))
        end)
        if ok and eta and eta > 0 and eta < 0.5 and miss < 8 then return string.format("%s, passing %.1f studs from you", b.Name, miss), dist, eta, miss end
    end
end

local function canPressF() return not holding and not iskeypressed(KEY_BLOCK) end
local function pressF(c, expected, dist, what, isSkill)
    keypress(KEY_BLOCK)
    holding, releaseAt = true, expected + 0.08
    press = { form = formOf(c), id = c.Address, at = now, expected = expected, dist = dist, what = what, isSkill = isSkill, health = health, inDomain = inDomain, oldBlock = has(myInfo, "Block") }
end
local function findMarks()
    local seen = {}
    newMark = nil
    for _, k in ipairs(myRoot:GetChildren()) do
        local n = k.Name
        if n == "Dodge" or n == "BlockHit" then
            seen[k.Address] = true
            if not marks[k.Address] and newMark ~= "Dodge" and not (n == "Dodge" and has(myInfo, "InDash")) then newMark = n end
        end
    end
    marks = seen
end
local function judgePress()
    local p = press
    if not p then return end
    if not p.seen and has(myInfo, "Block") then p.seen = now end
    if not p.result then
        if newMark == "Dodge" then p.result = "dodged"
        elseif p.inDomain then
        elseif newMark == "BlockHit" and now - p.at > 0.02 then p.result = "blocked"
        elseif health < p.health - 0.5 then p.result = "hit" end
        if p.result then p.struckAt = now end
    end
    if now < p.expected + 0.2 then return end

    if p.result then count[p.result] = count[p.result] + 1
    elseif not p.isSkill and p.form and p.dist > PUNCH_RANGE and (punchReach[p.form] or 99) < 20 then punchReach[p.form] = math.max(PUNCH_RANGE, punchReach[p.form] - 1) end

    local gap = p.seen and p.struckAt and not p.oldBlock and p.struckAt - p.seen
    if not p.isSkill and p.struckAt then
        if gap and p.result == "dodged" then lead = lead - math.max(-0.003, math.min(0.003, (gap - BLOCK_GAP) * 0.1))
        elseif gap and p.result == "blocked" then lead = lead - math.max(0.004, math.min(0.02, (gap - BLOCK_GAP) * 0.4))
        elseif p.result == "hit" and (not p.seen or gap and gap <= 0) and p.struckAt - p.at < 0.12 then
            lateHits = lateHits + 1
            lead = lead + (lateHits > 1 and 0.012 or 0.004)
        end
        if p.result ~= "hit" then lateHits = 0 end
    end
    lead = math.max(0.02, math.min(0.12, lead))
    _G.AD_BLOCK_LEAD = lead
    log("F %s  (%s, dist %.1f)  gap %s  next lead %.0fms", p.result or "no contact", p.what, p.dist, gap and string.format("%.0fms", gap * 1000) or "?", lead * 1000)
    press = nil
    refresh()
end

local function learnReach(sig, dist, stopped)
    if not sig or sig == "Chase" or dist <= 12 then return end
    if stopped then farMiss[sig] = nil return end
    local far = farMiss[sig]
    if not far then farMiss[sig] = dist return end
    reach[sig], farMiss[sig] = math.max(12, math.min(reachOf(sig), math.min(far, dist) - 1)), nil
    log("   %s keeps missing from far away: reacting within %.0f studs", sig, reach[sig])
end
local function eyeSkill()
    local moves = me:FindFirstChild("Moveset")
    return moves and moves:FindFirstChild("Eye Catching")
end
local function eyeReady(skill)
    local last = skill:GetAttribute("LastUse")
    return type(last) ~= "number" or last <= 0 or os.time() - last > skill.Value
end
local function eyeBlocked()
    local skill = eyeSkill()
    if not skill then return "no Eye Catching" end
    if not eyeReady(skill) then return "on cooldown" end
    if stuck(true) then return "you were stunned or mid-move" end
    if has(myInfo, "Block") or own.fAt and now - own.fAt < own.blockUp then return "you were blocking" end
    if myPunchAt and now - myPunchAt < own.early then return "you had just started a punch" end
end
local function myState()
    local names = {}
    for _, k in ipairs(myInfo and myInfo:GetChildren() or {}) do if k.Name ~= "Cancel" then names[#names + 1] = k.Name end end
    if myPunchAt then names[#names + 1] = string.format("punching for %.0fms", (now - myPunchAt) * 1000) end
    if own.fAt then names[#names + 1] = string.format("F down for %.0fms", (now - own.fAt) * 1000) end
    return #names > 0 and table.concat(names, ",") or "free"
end
local function tryEye(reason, attacker, dist)
    if not on.counter or eye or now < eyeNext or eyeBlocked() then return end
    local skill = eyeSkill()
    eyeKey = 0x30 + (skill:GetAttribute("Key") or 3)
    if iskeypressed(eyeKey) then return end
    keypress(eyeKey)
    eyeKeyUp, eyeNext = now + 0.06, now + 0.12
    eye = { at = now, skill = skill, last = skill:GetAttribute("LastUse"), health = health, key = reason, who = attacker, dist = dist, mine = myState(), what = string.format("%s by %s, dist %.1f", reason, attacker, dist) }
    return true
end
local function learnFromEye(e, caught)
    if e.key:find("^thrown") then return end
    local late = e.hurt and (not e.up or e.hurt - e.up < 0.03)
    local result = caught and "caught" or late and "late" or e.hurt and "through" or "missed"
    if e.key ~= "punch" then
        if result ~= "late" then learn(outcomes, e.key, result, 6) end
        return
    end
    local margin = caught and e.up and e.caught - e.up
    if late then eyeLead = eyeLead + 0.01
    elseif margin and margin < 0.12 then eyeLead = eyeLead - math.max(-0.005, math.min(0.005, (margin - 0.04) * 0.2)) end
    eyeLead = math.max(0.085, math.min(0.14, eyeLead))
    _G.AD_EYE_LEAD, dirty = eyeLead, true
end
local function judgeEye()
    local e = eye
    if not e then return end
    local countering = has(myInfo, "Counter") or has(myInfo, "IFrame")
    if has(myInfo, "Counter") and not e.up then e.up = now end
    if has(myInfo, "IFrame") and not e.caught then
        e.caught = now
        if e.track and e.track.skillAt ~= e.skillAt then e.sig = nil end
    end
    if not e.started then
        if countering or e.skill:GetAttribute("LastUse") ~= e.last then e.started = now
        elseif now - e.at > 0.11 then
            log("EYE ignored by the game  (%s)  you: %s", e.what, e.mine)
            eye = nil
            return
        end
    end
    if health < e.health - 0.5 and not e.hurt and not inDomain then e.hurt = now end
    if not e.started then return end
    local busy = countering or has(myInfo, "InSkill") and not has(myInfo, "NoSprint")
    if now - e.at < 3 and (busy or now - e.started < 0.3) then return end
    local caught = e.caught and (not e.hurt or e.caught < e.hurt)
    if caught then
        count.caught = count.caught + 1
        refresh()
        if e.sig and e.caught - e.started > 0.02 then learnHit(e.sig, e.caught - e.skillAt) end
    end
    log("EYE %s  (%s)  started after %.0fms", caught and "CAUGHT" or e.hurt and "HIT" or "missed", e.what, (e.started - e.at) * 1000)
    learnFromEye(e, caught)
    if caught or not e.hurt then learnReach(e.sig, e.dist, caught) end
    eye = nil
end

local function swordPress(what, dist)
    if swordTry or guarding or not canPressF() or stuck() or has(myInfo, "Counter") or has(myInfo, "IFrame") then return false end
    if whiffAt and now - whiffAt < SWORD_LOCK then lockedAt = now return false end
    keypress(KEY_BLOCK)
    holding, releaseAt = true, now + SWORD_HOLD
    swordTry = { at = now, what = what, dist = dist, health = health }
    return true
end
local function judgeSword()
    local t = swordTry
    if not t then return end
    if has(myInfo, "Counter") and not t.up then t.up = now end
    local result = has(myInfo, "IFrame") and "dodged" or health < t.health - 1 and "hit"
    if not result and now - t.at <= (t.up and 0.4 or 0.15) then return end
    if not result and not t.up then
        lockedAt = now
        release()
        if t.track and t.track.swFlag == t.flag then t.track.swUsed = false end
    end
    if result == "dodged" or not result and t.up then learnReach(t.sig, t.dist, result == "dodged") end
    if result then count[result] = count[result] + 1 end
    local resting = whiffAt and t.at - whiffAt < SWORD_REST
    local punch, margin = t.what:find("^punch") ~= nil, t.up and now - t.up
    if punch and result == "dodged" and margin and margin < 0.12 then swordLead = swordLead - math.max(-0.005, math.min(0.005, (margin - 0.04) * 0.2))
    elseif punch and result == "hit" and not t.up and not resting and now - t.at < 0.1 then swordLead = swordLead + 0.01
    elseif punch and not result and t.up and t.dist > 9 then swordReach = math.max(8.5, swordReach - 0.25) end
    if punch and not result and t.up and (t.side or 0) > 4 then swordSide = math.max(SWING.side, swordSide - 0.25) end
    swordLead = math.max(0.07, math.min(0.12, swordLead))
    _G.AD_SWORD_LEAD, _G.AD_SWORD_REACH, dirty = swordLead, swordReach, true
    if t.key and (t.up or result) and not (resting and not t.up) then learn(outcomes, t.key, result == "dodged" and "caught" or result == "hit" and t.up and now - t.up > 0.03 and "through" or "missed", 6) end
    if result == "dodged" then whiffAt = nil elseif not result and t.up then whiffAt = t.at end
    if result == "hit" and resting and not t.up then log("   that hit came while the last wasted dodge was recharging") end
    log("sword %s after %.0fms  (%s, dist %.1f)", result or t.up and "nothing landed" or "ignored by the game", (now - t.at) * 1000, t.what, t.dist)
    swordTry = nil
    refresh()
end
local function trackMyPunch()
    local m1 = me:GetAttribute("LastM1")
    if m1 ~= myM1 or not has(myInfo, "InSkill") or not has(myInfo, "NoSprint") then myM1, myPunchAt = m1, nil
    elseif not myPunchAt then myPunchAt = now end
end
local function trackMotion(s, root)
    local rel = root.Position - myPos
    local path = s.path
    local was = path and path[#path]
    if was and now - was.t < 0.1 then
        local moved = (rel - was.rel).Magnitude
        if moved > SWAP.jump and moved > SWAP.speed * (now - was.t) then s.jumpAt, s.jumpCloser, path = now, rel.Magnitude < was.rel.Magnitude, nil end
    end
    if not path or now - path[#path].t > 0.3 then path = {} s.path, s.vel, s.turn = path, nil, nil end
    local look = root.CFrame.LookVector
    s.heading = math.atan2(look.X, look.Z)
    path[#path + 1] = { t = now, rel = rel, heading = s.heading }
    while path[2] and now - path[2].t >= 0.04 do table.remove(path, 1) end
    local took = now - path[1].t
    if took >= 0.03 then
        local vel = (rel - path[1].rel) / took
        s.vel = vel.Magnitude < 150 and vel or nil
        s.turn = ((s.heading - path[1].heading + math.pi) % (2 * math.pi) - math.pi) / took
    end
    return rel
end
local function longPunch(form) return form == "Sukuna" and punchReach[form] - 2.5 or nil end
local function aimAt(root, rel)
    local look = root.CFrame.LookVector
    local size = math.sqrt((look.X ^ 2 + look.Z ^ 2) * (rel.X ^ 2 + rel.Z ^ 2))
    return size > 0.01 and -(look.X * rel.X + look.Z * rel.Z) / size or 0
end
local function punchLands(s, info, flag, lastM1, rel)
    if not flag or not has(info, "NoSprint") then return false, "cancelled" end
    if lastM1 ~= s.m1 or has(info, "Stun") or has(info, "Knockback") then return false end
    if myPunchAt and myPunchAt <= s.start and now - myPunchAt < MY_PUNCH and rel.Magnitude < PUNCH_LANDS then return false end
    local left = math.max(0, s.start + windupFor(s.moveset) - now)
    local dist = rel.Magnitude
    local leaving = s.vel and dist > 0.5 and s.vel:Dot(rel / dist) or 0
    if dist + leaving * left > (longPunch(s.form) or PUNCH_LANDS) then return false, "out of reach by the time it lands" end
    return true
end
local function swingArea(s, rel, left)
    local there = s.vel and rel + s.vel * left / 2 or rel
    local heading = s.heading + (s.turn or 0) * left / 2
    local x, z = math.sin(heading), math.cos(heading)
    return -(there.X * x + there.Z * z), math.abs(there.X * z - there.Z * x)
end
local function punchFake(s, root, rel)
    if not s.feintBefore and has(root, "Feint") then return "cancelled" end
    if s.away then return "thrown facing away from you" end
    if aimAt(root, rel) < PUNCH_AIM then return "not aimed at you" end
    local left = math.max(0, s.start + windupFor(s.moveset) - now)
    if s.vel and s.vel.Y > RISE_SPEED and rel.Y + s.vel.Y * left > RISE_OVER then return "jumping over you" end
    if not longPunch(s.form) then
        local ahead, side = swingArea(s, rel, left)
        if ahead < COUNTER.ahead or side > COUNTER.side then return "swinging past you" end
    end
end

local function chaseLands(s, root, rel)
    local left = s.skillAt + CHASE_LANDS - now
    if left < 0.03 then return false end
    local there = s.vel and rel + s.vel * left or rel
    if there.Magnitude > CHASE_REACH then return false end
    local look = root.CFrame.LookVector
    local ax, az, bx, bz = look.X, look.Z, -there.X, -there.Z
    local size = math.sqrt((ax * ax + az * az) * (bx * bx + bz * bz))
    return size > 0.01 and (ax * bx + az * bz) / size >= CHASE_AIM
end

local function newSound(s, root, name)
    for _, k in ipairs(root:GetChildren()) do
        if k.Name == name and not (s.sounds and s.sounds[k.Address]) then return true end
    end
    return false
end
local function chanceToLand(s, root, rel, leaving)
    local who = habits[s.name] or { first = 0, next = 0, all = 0, proof = 0, punish = PUNISH }
    habits[s.name], who.seen = who, os.time()
    local kind = s.combo > 1 and "next" or "first"
    local side = s.vel and math.sqrt(math.max(0, s.vel.X ^ 2 + s.vel.Z ^ 2 - leaving ^ 2)) or 0
    local z = HABIT[1] + HABIT[2] * math.min(1.5, math.max(0, rel.Magnitude - 6) / 4) + HABIT[3] * math.min(side, 60) / 30
        + (kind == "next" and s.landed == false and HABIT[4] or 0) + HABIT[5] * math.min(1, math.max(0, 0.8 - aimAt(root, rel))) + who.all + who[kind]
    return 1 / (1 + math.exp(-z)), who, kind
end
local function baitedCounter(s, root, rel, ready)
    if not s.guess or s.guess.at ~= s.start then
        if stuck(true) or has(myInfo, "IFrame") or has(myInfo, "InDash") then return end
        local dist = rel.Magnitude
        local chance, who, kind = chanceToLand(s, root, rel, s.vel and dist > 0.5 and s.vel:Dot(rel / dist) or 0)
        s.guess = { at = s.start, who = who, kind = kind, chance = chance, eye = true, skip = ready and chance < (on.dodge and COUNTER.chance or COUNTER.alone) }
    end
    if s.guess.skip then return string.format("looks like a bait, %.0f%% chance to land", s.guess.chance * 100) end
end
local function guessPunch(s, root, rel, leaving)
    if s.guess or stuck() then return false end
    local chance, who, kind = chanceToLand(s, root, rel, leaving)
    s.guess = { at = s.swAt, who = who, kind = kind, chance = chance, doubt = chance < who.punish / (1 + who.punish) }
    s.guess.skip = s.guess.doubt and who.proof >= HABIT_PROOF
    return s.guess.skip
end
local function judgeGuess(s, info)
    local f = s.faked
    if f and (hurtNow or caughtNow or now - f.at > 0.9) then
        f.who.punish = f.who.punish + PUNISH_STEP * ((now - f.at <= 0.9 and 1 or 0) - f.who.punish)
        s.faked = nil
    end
    local g = s.guess
    if not g then return end
    local age = now - g.at
    local landed = (hurtNow or caughtNow or g.eye and newMark) and age > 0.14 and age < 0.29
    if not landed and age < 0.3 then
        if has(info, "Stun") or has(info, "Knockback") then
            g.stunned = g.stunned or now
            if now - g.stunned > 0.05 then s.guess = nil end
        end
        return
    end
    s.guess = nil
    if age > 0.6 then return end
    s.landed = landed
    local who, off = g.who, (landed and 1 or 0) - g.chance
    who.all, who[g.kind] = (who.all + HABIT_STEP * off) * 0.995, (who[g.kind] + HABIT_STEP * off) * 0.995
    dirty = true
    if g.eye then
        if g.skip then log("%s: saved the counter on %s's punch, I gave it a %.0f%% chance to land", landed and "wrong call" or "good call", s.name, g.chance * 100) end
        return
    end
    if g.doubt then who.proof = math.max(-1.5, math.min(3, who.proof * 0.9 + (landed and -1 or who.punish))) end
    if not landed and not s.faked then s.faked = { at = g.at + 0.12, who = who } end
    if g.skip then
        log("%s: left %s's punch alone, I gave it a %.0f%% chance to land", landed and "wrong call" or "good call", s.name, g.chance * 100)
        if landed then count.hit = count.hit + 1 refresh() end
    end
end
local function justJumped(s, within) return s.jumpAt ~= nil and now - s.jumpAt < within end
local function afterJump(s, root, rel)
    if s.jumpCloser then s.guess = nil end
    s.dueDist, s.swFar, s.swOff = nil, false, false
    if s.swSkipped then s.swUsed, s.swSkipped = false, false end
    if s.start and not s.item then s.away = aimAt(root, rel) < 0 end
end
local function swordWatch(c, root, info, flag, s, skill, rel)
    judgeGuess(s, info)
    if not flag then s.swFlag = nil return end
    if s.swFlag ~= flag.Address then s.swFlag, s.swAt, s.swUsed, s.swFar, s.swOff, s.swSkipped, s.swFeint = flag.Address, now, false, false, false, false, has(root, "Feint") end
    local punch, age = has(info, "NoSprint") and not has(info, "Item"), now - s.swAt
    if punch and s.punchFlag ~= s.swFlag then
        s.combo = s.punchSeen and now - s.punchSeen < 0.9 and s.combo + 1 or 1
        s.punchFlag, s.punchSeen = s.swFlag, now
    end
    if punch and s.swFar and hurtNow and age > 0.15 and age < 0.27 then
        swordReach, s.swFar, dirty = math.min(12, swordReach + 0.5), false, true
        log("   punches reach further than expected: dodging from %.1f studs", swordReach)
    end
    if punch and s.swOff and not s.swUsed and hurtNow and age > 0.15 and age < 0.27 then
        s.swOff, swordSide = false, math.min(9, swordSide + 1)
        log("   %s hit you from the side or behind: watching a wider swing now", c.Name)
    end
    if s.swUsed then return end
    local dist = rel.Magnitude
    local leaving = s.vel and dist > 0.5 and s.vel:Dot(rel / dist) or 0
    local close
    if punch then
        local windup = windupFor(c:GetAttribute("Moveset") or "none")
        if age < windup - swordLead - math.max(0, frameTime - 0.02) or age > math.max(0.15, windup - (justJumped(s, 0.06) and SWAP.latest or SWORD_LATEST)) then return end
        local ahead, side = swingArea(s, rel, math.max(0, windup - age))
        local sure = age < windup - SWING.wait and SWING.sure or 0
        s.swFar = dist < PUNCH_LOOK and ahead > swordReach - 1
        s.swOff = dist < PUNCH_LOOK and not s.swFar and (ahead < SWING.back or side > swordSide)
        s.swSide = side
        close = dist < PUNCH_LOOK and ahead >= SWING.back + sure and ahead <= swordReach - 1 - sure and side <= swordSide - sure
            and (s.swFeint or not has(root, "Feint"))
        if longPunch(formOf(c)) then close = threatens(root, longPunch(formOf(c)), 5) end
    elseif not skill then return
    elseif s.sig == "Chase" then
        if now - s.skillAt > CHASE_OVER or newSound(s, root, "Fist") then s.swUsed = true return end
        close = threatens(root, s.vel and 26 or 16, 10) and dist + leaving * 0.1 <= 14
    else close = threatens(root, reachOf(s.sig)) and worthCountering(s, "sword " .. s.sig, s.skillAt) end
    if close and punch and guessPunch(s, root, rel, leaving) then s.swUsed, s.swSkipped = true, true return end
    if close and swordPress((punch and "punch" or s.sig or "skill") .. " by " .. c.Name, dist) then
        s.swUsed = true
        if punch then swordTry.side = s.swSide
        elseif s.sig then swordTry.key, swordTry.sig, swordTry.track, swordTry.flag = "sword " .. s.sig, s.sig, s, s.swFlag end
    end
end

local function sureSig(s) return (s.skillDist < 12 or s.sig == "Chase") and s.sig or nil end

local function watch(c, root, active, swordless, eyeBusy)
    local s = state[c.Address] or {}
    state[c.Address] = s
    local info, lastM1 = c:FindFirstChild("Info"), c:GetAttribute("LastM1")
    local flag = info and skills.flag(c, info)
    local apart = (root.Position - myPos).Magnitude
    local dodging = active and on.dodge
    s.name = c.Name
    local rel = trackMotion(s, root)
    if s.jumpAt == now then afterJump(s, root, rel) end
    if not s.start and s.known and flag and flag.Value == false and has(info, "NoSprint") and has(info, "NoJump") then
        s.start, s.punchAt, s.m1, s.used, s.item, s.form, s.timed = now, now, lastM1, false, has(info, "Item"), formOf(c), false
        s.moveset = s.item and itemName(c) or c:GetAttribute("Moveset") or "none"
        s.away, s.fake, s.feintBefore = not s.item and aimAt(root, rel) < 0, nil, has(root, "Feint")
        if active and not s.item then
            s.combo = s.punchSeen and now - s.punchSeen < 0.9 and s.combo + 1 or 1
            s.punchSeen = now
        end
    end
    local skill = trackSkill(c, root, info, flag, s, apart)
    if swordless then swordWatch(c, root, info, flag, s, skill, rel) elseif active then judgeGuess(s, info) end

    if (hurtNow or newMark) and s.punchAt and not s.timed and apart < PUNCH_LOOK then
        local took = now - s.punchAt
        if took > (s.item and 0.2 or 0.14) and took < (s.item and 0.6 or 0.27) then
            s.timed = true
            learn(windups, s.moveset, took, 9)
        end
    end
    local punchAge = hurtNow and s.punchAt and not s.item and not s.isSkill and now - s.punchAt
    if punchAge and punchAge > 0.15 and punchAge < 0.27 and not justJumped(s, SWAP.settle) and apart > punchRange(s.form) - 1 and apart < 40 and threatens(root, 40, 5) then
        punchReach[s.form] = apart + 2
        log("   %s punch can hit from %.0f studs", s.form, apart)
    end
    if (hurtNow or caughtNow) and s.skillAt and s.isSkill and s.cues and not s.itemUse and apart < 25 then
        if caughtNow and swordless and not s.hitMe and s.sig and sureSig(s) then learnHit(s.sig, now - s.skillAt) s.hitMe = true end
        learnCues(s)
    end
    if hurtNow and s.skillAt and s.isSkill and not s.hitMe and not s.start and now - s.skillAt < 0.9 then
        s.hitMe = true
        if sureSig(s) then learnHit(s.sig, now - s.skillAt) end
        if s.sig and s.dueDist and not justJumped(s, SWAP.settle) and s.dueDist + 3 > reachOf(s.sig) then
            reach[s.sig] = math.min(60, s.dueDist + 3)
            log("   %s can hit from %.0f studs", s.sig, s.dueDist)
        end
    end

    if has(info, "Throwable") then s.carrying, s.throwAt = true, nil
    elseif s.carrying then
        s.carrying = false
        if flag then s.throwAt = now + math.max(0, THROW_RELEASE + apart / THROW_SPEED - SKILL_LEAD) end
    end
    if s.throwAt and now > s.throwAt + 0.4 then s.throwAt = nil
    elseif s.throwAt and active and now >= s.throwAt then
        local close, dist = threatens(root, THROW_RANGE)
        if close and tryEye("thrown object", c.Name, dist) then s.throwAt = nil end
    end

    local held, swing = s.start and now - s.start, false
    if held and s.item then swing = held >= windupFor(s.moveset) - SKILL_LEAD
    elseif held then swing = held >= windupFor(s.moveset) - eyeLead - math.max(0, frameTime - 0.02) and held < windupFor(s.moveset) - EYE_STARTS end
    if active and skill then
        local close, dist = threatens(root, reachOf(s.sig), s.sig == "Chase" and 2 or nil)
        local why = close and on.counter and not s.pressed and not s.told and eyeBlocked()
        local lands = close and not NO_COUNTER[s.sig] and (s.sig ~= "Chase" or chaseLands(s, root, rel))
        if close and NO_COUNTER[s.sig] and not why then why = "goes through the counter" end
        if close and not lands and not why then why = "going to miss you" end
        if lands and not why and not worthCountering(s, s.sig, s.skillAt) then lands, why = false, "the counter keeps failing on it" end
        if lands and tryEye(s.sig, c.Name, dist) then
            s.pressed = true
            eye.sig, eye.skillAt, eye.track = sureSig(s), s.skillAt, s
        elseif on.counter and not s.pressed and not s.told and dist < 30 and now - s.skillAt > s.due + 0.1 then
            s.told = true
            log("skipped %s by %s, dist %.1f%s", s.sig, c.Name, dist, not close and ": too far or facing away" or why and ": " .. why or "")
        end
    elseif active and swing then
        local range = longPunch(s.form) or PUNCH_LOOK
        if s.item then range = held >= CHARGE_AT and CHARGE_RANGE or ITEM_RANGE end
        local close, dist = threatens(root, range, not s.item and 5 or nil)
        if s.item then
            if close and flag and not has(info, "Knockback") and worthCountering(s, s.moveset, s.start) then tryEye(s.moveset, c.Name, dist) end
        else
            local lands, why = punchLands(s, info, flag, lastM1, rel)
            if lands then why = punchFake(s, root, rel) end
            if close and lands and not why then why = baitedCounter(s, root, rel, on.counter and not eye and not eyeBlocked()) end
            if close and lands and not why then
                if tryEye("punch", c.Name, dist) then s.fake = nil end
            elseif why and dist < PUNCH_LOOK and on.counter and not eye and not eyeBlocked() then s.fake = string.format("%s, dist %.1f: %s", c.Name, dist, why) end
        end
    end

    local needFree = false
    local swingRange = s.item and ITEM_RANGE or s.form and punchRange(s.form)
    if shrineAt then
        if s.start and now - s.start < 0.3 and threatens(root, swingRange, 5) then needFree = true end
        local sk = on.counter and s.isSkill and s.skillAt and flag and s.due and not s.pressed and eyeSkill()
        local age = sk and now - s.skillAt - s.due
        if sk and age > -0.1 and age < SKILL_LATE and apart < reachOf(s.sig) and eyeReady(sk) then needFree = true end
    end

    local steady = dodging and not press and s.isSkill and s.skillAt and flag and not s.stance and not s.pressed and not s.fUsed and steadyHit(s.sig)
    if steady then
        local expected = s.skillAt + steady
        if now > expected then s.fUsed = true
        elseif now >= expected - lead and not stuck() and not eye and canPressF() then
            s.fUsed = true
            local close, dist = threatens(root, 14)
            if close then pressF(c, expected, dist, s.sig, true) end
        end
    end

    local refused = eye and eye.track == s and not eye.started and now - eye.at > 0.07
    if dodging and not press and s.isSkill and s.sig == "Chase" and s.skillAt and flag and (not s.pressed or refused) and not s.fUsed and now - s.skillAt >= CHASE_LANDS - lead then
        local closing = s.vel and apart > 0.5 and math.min(0, s.vel:Dot(rel / apart)) or 0
        if now - s.skillAt > 0.65 then s.fUsed = true
        elseif not stuck() and (not eye or refused) and canPressF() and apart + closing * 0.08 <= 14 and threatens(root, 26, 10) then
            s.fUsed = true
            pressF(c, now + lead, apart, "Chase", true)
            releaseAt = now + 0.35
        end
    end

    if not s.start then return needFree end
    held = now - s.start
    if s.fake and (held >= windupFor(s.moveset) or not flag) then
        if not eye then log("ignored punch by %s", s.fake) end
        s.fake = nil
    end
    if lastM1 ~= s.m1 then s.start = nil
    elseif held > (s.item and 3 or 0.8) or (not flag and held > 0.05) then s.start = nil
    elseif dodging and not s.used and not press then
        local expected = s.start + windupFor(s.moveset)

        if now >= expected - lead and (now > expected or not stuck()) then
            s.used = true
            local close, dist = threatens(root, swingRange, not s.item and BLOCK_NEAR or nil)
            if not close and not s.item then close = threatens(root, PUNCH_LOOK, 5) and punchLands(s, info, flag, lastM1, rel) end
            if close and now <= expected and not eyeBusy and not (eye and not eye.started) and canPressF() then pressF(c, expected, dist, s.item and s.moveset or "punch", false) end
        end
    end
    return needFree
end

local function shrineBlock(dodging, needFree, lost)
    if shrineAt and shrineAt ~= shrineSeen then shrineSeen, slashes, slashDamage, noBlockAt = shrineAt, 0, 0, nil end
    if inDomain and shrineAt and lost > 0.3 then slashes, slashDamage = slashes + 1, slashDamage + lost end
    local busy = ismouse1pressed() or iskeypressed(0x52)
    for k = 0x31, 0x34 do busy = busy or iskeypressed(k) end
    local want = dodging and inDomain and shrineAt and now - shrineAt > SHRINE_SLASHES and not needFree and not eye and not busy
    if not want or has(myInfo, "Block") then noBlockAt = nil
    elseif not noBlockAt then noBlockAt = now
    elseif now - noBlockAt > 0.25 and not holding then
        keyrelease(KEY_BLOCK)
        guarding, guardNext, noBlockAt = false, now + 0.03, now
        return
    end
    if guarding and not want then release()
    elseif guarding and not iskeypressed(KEY_BLOCK) then keypress(KEY_BLOCK)
    elseif want and not guarding and now >= guardNext and canPressF() then
        keypress(KEY_BLOCK)
        guarding = true
    end
end

local function step()
    now = tick()
    if lastStep then frameTime = frameTime + (math.min(now - lastStep, 0.15) - frameTime) * 0.1 end
    lastStep = now
    if holding and now >= releaseAt then release() end
    if eyeKeyUp and now >= eyeKeyUp then releaseEye() end
    own.fAt = iskeypressed(KEY_BLOCK) and (own.fAt or now) or nil
    local front = isrbxactive()
    if front ~= focused then focused = front log(front and "Roblox is in front again" or "paused: Roblox is not the front window") end
    if not front then
        release()
        releaseEye()
        unstickUntil = nil
        return
    end
    unstickUntil = unstickUntil or now + 0.5
    if now < unstickUntil then unstick() end

    if menu.pressed("unload") then _G.AD_STOP() return end
    for _, id in ipairs({ "dodge", "counter", "sword" }) do if menu.pressed(id) then flip(id) end end
    if menu.pressed("hide") then menu.toggle() end

    me = lp.Character
    myRoot = me and me:FindFirstChild("HumanoidRootPart")
    local hum = me and me:FindFirstChild("Humanoid")
    if not myRoot or not hum then release() releaseEye() press, eye, swordTry = nil, nil, nil return end
    pickFor(me:GetAttribute("Moveset"))
    myPos, health, myInfo = myRoot.Position, hum.Health, me:FindFirstChild("Info")
    local lost = lastHealth and lastHealth - health or 0
    local bleeds = 0
    for _, k in ipairs(myRoot:GetChildren()) do if k.Name == "Bleed" then bleeds = bleeds + 1 end end
    if me:GetAttribute("Moveset") == "Haruta" and bleeds > myBleeds and lost > 2.5 and lost < 3.5 then
        for _, t in ipairs({ press or 0, swordTry or 0, eye or 0 }) do if t ~= 0 then t.health = t.health - lost end end
        lost = 0
    end
    myBleeds = bleeds
    local safe = has(myInfo, "IFrame")
    caughtNow = safe and not wasSafe and wasCountering
    wasSafe, wasCountering = safe, has(myInfo, "Counter")
    trackMyPunch()
    findMarks()
    judgePress()
    judgeEye()
    judgeSword()
    inDomain = has(myInfo, "DomainTag")
    if shrineAt and not inDomain and now - shrineAt > 2.5 then
        shrineAt = nil
        if slashes > 0 then log("Shrine over: %d slashes, %.0f damage", slashes, slashDamage) end
    end
    hurtNow = not inDomain and lost > 0.5
    if hurtNow and lockedAt and not swordTry and now - lockedAt < 0.25 then
        lockedAt, count.hit = nil, count.hit + 1
        log("hit while the last wasted dodge was recharging")
        refresh()
    end
    lastHealth = health

    local moveset = health > 0 and me:GetAttribute("Moveset")
    local active, swordless = moveset == "Charles", moveset == "Haruta" and on.sword and has(myInfo, "Sword")
    if active or swordless then
        local name, dist, eta, miss = incoming()
        if name and active then if eta > own.thrown then tryEye("thrown " .. name, "someone", dist) end
        elseif name and eta < 0.12 and miss < 5 then swordPress("thrown " .. name, dist) end
    end

    skills.watch()
    local eyeBusy, needFree = eye and (not eye.started or now - eye.started < 0.6 or has(myInfo, "InSkill")), false
    for _, c in ipairs(workspace.Characters:GetChildren()) do
        local root = enemyRoot(c)
        if root and (root.Position - myPos).Magnitude < 60 and watch(c, root, active, swordless, eyeBusy) then needFree = true end
    end
    shrineBlock(active and on.dodge, needFree, lost)
    if dirty and not eye and not press and now - savedAt > SAVE_EVERY then saveMemory() end
end

_G.AD_STOP = function()
    if not running then return end
    running = false
    release()
    releaseEye()
    if conn then pcall(function() conn:Disconnect() end) end
    menu.remove()
    saveMemory()
    log("unloaded")
end
_G.AD_STATS = function()
    return string.format("enabled=%s eye=%s sword=%s dodged=%d blocked=%d hit=%d caught=%d lead=%.0fms", tostring(on.dodge), tostring(on.counter), tostring(on.sword),
        count.dodged, count.blocked, count.hit, count.caught, lead * 1000)
end
local function guarded(f, ...)
    local ok, e = pcall(f, ...)
    if not ok and e ~= lastErr then lastErr = e log("ERROR %s", tostring(e)) end
end
conn = game:GetService("RunService").Heartbeat:Connect(function()
    if running then guarded(step) end
    if running then guarded(menu.step, tick(), isrbxactive() == true) end
end)
log("loaded: the menu shows the keys")
pickFor(lp.Character and lp.Character:GetAttribute("Moveset"))
