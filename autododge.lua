local KEY_BLOCK = 0x46
local PUNCH_RANGE, ITEM_RANGE, SKILL_RANGE, CHARGE_RANGE, THROW_RANGE = 10, 14, 20, 25, 60
local PUNCH_WINDUP, ITEM_WINDUP = 0.205, 0.315
local BLOCK_GAP = 0.025
local PUNCH_LEAD, SKILL_LEAD = 0.14, 0.1
local SKILL_LATE, SKILL_GUESS = 0.4, 0.28
local CHARGE_AT, THROW_RELEASE, THROW_SPEED = 0.7, 0.2, 60
local SWORD_FROM, SWORD_UNTIL, SWORD_HOLD = 0.08, 0.17, 0.25
local SHRINE_SLASHES = 4.2

if type(_G.AD_STOP) == "function" then pcall(_G.AD_STOP) end

local function remembered(name, defaults)
    local t = _G[name] or {}
    for k, v in pairs(defaults) do if t[k] == nil then t[k] = v end end
    _G[name] = t
    return t
end

local hitTimes = remembered("AD_HITS", {
    ["Itadori|Crack|late"] = { 0.40 }, ["Itadori|Crack|early"] = { 0.458 }, ["Itadori|Startup|late"] = { 0.485 }, ["Itadori|StanceKick"] = { 0.35 },
    ["Gojo|LapseBlue|late"] = { 0.535 }, ["Gojo|Wind|early"] = { 0.506 }, ["Gojo|Teleport2|early"] = { 0.667 }, ["Hakari|Charge|early"] = { 0.702 },
    ["Hakari|ReserveDoors"] = { 0.35 }, ["Hakari|FeverBreakerHold"] = { 0.52 }, ["Sukuna|DismantleHold"] = { 0.37 }, ["Chase"] = { 0.365 },
})
local reach = remembered("AD_REACH", {
    ["Gojo|LapseBlue|late"] = 46, ["Gojo|Wind|early"] = 46, ["Gojo|Teleport2|early"] = 37, ["Hakari|ReserveDoors"] = 26,
    ["Sukuna|DismantleHold"] = 30, ["Sukuna|silent"] = 37, ["Chase"] = 16,
})
local punchReach = remembered("AD_PUNCH", { ["Sukuna"] = 22.5 })
local windups = remembered("AD_WINDUPS", {})
local lead = _G.AD_LEAD or 0.07
local MARKERS = { "ReserveDoors", "FeverBreakerHold", "DismantleHold" }
local NOISE = { Water = true, Dash = true, Feint = true, Fist = true, Swing = true, BodyPosition = true, GrabWeld = true }

local lp = game:GetService("Players").LocalPlayer
local SAVED = { counter = "AD_EYE", dodge = "AD_ENABLED", sword = "AD_SWORD" }
local NAMES = { counter = "auto counter", dodge = "perfect block", sword = "Lucky Coward auto dodge" }
local on = {}
for id, name in pairs(SAVED) do on[id] = _G[name] ~= false end
local count = { dodged = 0, blocked = 0, caught = 0, hit = 0 }
local now, me, myRoot, myInfo, myPos, health
local running, focused, conn, lastErr, lastHealth = true, true, nil, nil, nil
local hurtNow, inDomain = false, false
local holding, releaseAt = false, 0
local guarding, guardNext = false, 0
local press, swordTry, eye
local eyeKey, eyeKeyUp, eyeNext = nil, nil, 0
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
local function flip(id)
    on[id] = not on[id]
    _G[SAVED[id]] = on[id]
    if id ~= "counter" and not on[id] then release() end
    log("%s %s", NAMES[id], on[id] and "on" or "off")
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
end
local function learnHit(sig, v)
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
    local t = sig and hitTimes[sig]
    if not t or #t < (sig:find("|silent", 1, true) and 3 or 1) then return nil end
    return sorted(t)[#t >= 4 and 2 or 1]
end

local function steadyHit(sig)
    local t = sig and sig ~= "Chase" and not sig:find("|silent", 1, true) and hitTimes[sig]
    if not t or #t == 0 then return nil end
    local s, n = sorted(t), 0
    for _, v in ipairs(s) do if v < s[1] + 0.06 then n = n + 1 end end
    return s[math.ceil(n / 2)]
end

local function reachOf(sig) return sig and reach[sig] or SKILL_RANGE end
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

local function trackSkill(c, root, info, flag, s, dist)
    if flag then
        local punch = has(info, "NoSprint")
        s.flagSeen = now
        if not s.skillAt or (s.isSkill and punch) then
            s.skillAt, s.isSkill, s.skillDist, s.itemUse = now, not punch, dist, has(info, "Item")
            s.sig, s.due, s.dueDist, s.stance, s.kick, s.told, s.pressed, s.fUsed, s.hitMe = nil, nil, nil, nil, nil, nil, nil, nil, nil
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

    local age, who = now - s.skillAt, s.itemUse and "item" or formOf(c)
    if has(info, "DomainData") then
        if who == "Sukuna" and s.castAt ~= s.skillAt then
            s.castAt, shrineAt = s.skillAt, s.skillAt
            log("Malevolent Shrine cast from %.0f studs", dist)
        end
        s.due = nil
        return false
    end

    if age < 0.15 and not s.kick and has(info, "Counter") then s.stance = true end
    if s.stance then
        if not flag or has(info, "Counter") then return false end
        s.stance, s.kick, s.skillAt, s.sig, s.due, s.dueDist = nil, true, now, who .. "|StanceKick", nil, nil
        age = 0
    end
    for _, m in ipairs(MARKERS) do
        if not s.sig and has(info, m) then s.sig = who .. "|" .. m end
    end
    if not s.sig and age < 0.25 then
        for _, k in ipairs(root:GetChildren()) do
            local n = k.Name
            if not (s.sounds and s.sounds[k.Address]) and not NOISE[n] and not (n:find("Force$") or n:find("^Hit") or n:find("^Ragdoll") or n:find("^Block")) then
                s.sig = n == "Chase" and n or who .. "|" .. n .. "|" .. (age < 0.07 and "early" or "late")
                break
            end
        end
    end
    if not s.sig and age >= SKILL_GUESS then s.sig = who .. "|silent" end
    local hit = hitTimeFor(s.sig)

    if not hit and (s.itemUse or has(info, "ItadoriCancel")) then return false end
    s.due = hit and math.max(0, hit - SKILL_LEAD) or SKILL_GUESS
    if age >= s.due and not s.dueDist then s.dueDist = dist end
    return flag ~= nil and age >= s.due and age < s.due + SKILL_LATE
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
        if ok and eta and eta > 0 and eta < 0.5 and miss < 8 then return b.Name, dist, eta end
    end
end

local function canPressF() return not holding and not iskeypressed(KEY_BLOCK) end
local function pressF(c, expected, dist, what, isSkill)
    keypress(KEY_BLOCK)
    holding, releaseAt = true, expected + 0.08
    press = { id = c.Address, at = now, expected = expected, dist = dist, what = what, isSkill = isSkill, health = health, inDomain = inDomain,
        oldBlockHit = has(myRoot, "BlockHit"), oldBlock = has(myInfo, "Block") }
end
local function judgePress()
    local p = press
    if not p then return end
    local b = myInfo and myInfo:FindFirstChild("Block")
    if b and not p.blockAt then
        p.seen = p.seen or now
        if b.Value > 0 then p.blockAt = b.Value end
    end
    if not p.result then
        if has(myRoot, "Dodge") then p.result = "dodged"
        elseif p.inDomain then
        elseif has(myRoot, "BlockHit") and now - p.at > 0.02 and not p.oldBlockHit then p.result = "blocked"
        elseif health < p.health - 0.5 then p.result, p.hurtAt = "hit", now end
    end
    if now < p.expected + 0.2 then return end

    if p.result then count[p.result] = count[p.result] + 1 end

    local gap = p.blockAt and p.hitAt and not p.oldBlock and p.hitAt - p.blockAt
    if gap and p.result and gap > -0.1 and gap < 0.12 then lead = lead - math.max(-0.02, math.min(0.02, (gap - BLOCK_GAP) * 0.4)) end

    if not gap and not p.isSkill and p.hurtAt and not p.seen and p.hurtAt - p.at < 0.09 then lead = lead + 0.012 end
    lead = math.max(0.02, math.min(0.12, lead))
    _G.AD_LEAD = lead
    log("F %s  (%s, dist %.1f)  gap %s  next lead %.0fms", p.result or "no contact", p.what, p.dist, gap and string.format("%.0fms", gap * 1000) or "?", lead * 1000)
    press = nil
    refresh()
end

local function eyeSkill()
    local moves = me:FindFirstChild("Moveset")
    return moves and moves:FindFirstChild("Eye Catching")
end
local function eyeReady(skill)
    local last = skill:GetAttribute("LastUse")
    return type(last) ~= "number" or last <= 0 or os.time() - last > skill.Value
end
local function tryEye(reason, attacker, dist)
    if not on.counter or eye or now < eyeNext or stuck(true) or has(myInfo, "Block") then return end
    local skill = eyeSkill()
    if not skill or not eyeReady(skill) then return end
    eyeKey = 0x30 + (skill:GetAttribute("Key") or 3)
    if iskeypressed(eyeKey) then return end
    keypress(eyeKey)
    eyeKeyUp, eyeNext = now + 0.06, now + 0.12
    eye = { at = now, skill = skill, last = skill:GetAttribute("LastUse"), health = health, what = string.format("%s by %s, dist %.1f", reason, attacker, dist) }
    return true
end
local function judgeEye()
    local e = eye
    if not e then return end
    local countering = has(myInfo, "Counter") or has(myInfo, "IFrame")
    if has(myInfo, "IFrame") and not e.caught then
        e.caught = now
        if e.track and e.track.skillAt ~= e.skillAt then e.sig = nil end
    end
    if not e.started then
        if countering or e.skill:GetAttribute("LastUse") ~= e.last then e.started = now
        elseif now - e.at > 0.11 then
            log("EYE ignored by the game  (%s)", e.what)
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
    eye = nil
end

local function swordPress(what, dist)
    if swordTry or guarding or not canPressF() or stuck() or has(myInfo, "Counter") or has(myInfo, "IFrame") then return false end
    keypress(KEY_BLOCK)
    holding, releaseAt = true, now + SWORD_HOLD
    swordTry = { at = now, what = what, dist = dist, health = health }
    return true
end
local function judgeSword()
    local t = swordTry
    if not t then return end
    if has(myInfo, "Counter") then t.up = true end
    local result = has(myInfo, "IFrame") and "dodged" or health < t.health - 1 and "hit"
    if not result and now - t.at <= 0.4 then return end
    if result then count[result] = count[result] + 1 end
    log("sword %s after %.0fms  (%s, dist %.1f)", result or t.up and "nothing landed" or "ignored by the game", (now - t.at) * 1000, t.what, t.dist)
    swordTry = nil
    refresh()
end
local function swordWatch(c, root, info, flag, s, skill)
    if not flag then s.swFlag = nil return end
    if s.swFlag ~= flag.Address then s.swFlag, s.swAt, s.swUsed = flag.Address, now, false end
    if s.swUsed then return end
    local punch, age = has(info, "NoSprint") and not has(info, "Item"), now - s.swAt
    if punch and (age < SWORD_FROM or age > SWORD_UNTIL) or not punch and not skill then return end
    local close, dist = threatens(root, punch and punchRange(formOf(c)) or reachOf(s.sig), punch and 5 or nil)
    if close and swordPress((punch and "punch" or s.sig or "skill") .. " by " .. c.Name, dist) then s.swUsed = true end
end

local function sureSig(s) return (s.skillDist < 12 or s.sig == "Chase") and s.sig or nil end

local function watch(c, root, active, swordless, eyeBusy)
    local s = state[c.Address] or {}
    state[c.Address] = s
    local info, lastM1 = c:FindFirstChild("Info"), c:GetAttribute("LastM1")
    local flag = info and info:FindFirstChild("InSkill")
    local apart = (root.Position - myPos).Magnitude
    local dodging = active and on.dodge
    if not s.start and flag and flag.Value == false and has(info, "NoSprint") and has(info, "NoJump") then
        s.start, s.punchAt, s.m1, s.used, s.item, s.form = now, now, lastM1, false, has(info, "Item"), formOf(c)
        s.moveset = s.item and itemName(c) or c:GetAttribute("Moveset") or "none"
    end
    local skill = trackSkill(c, root, info, flag, s, apart)
    if swordless then swordWatch(c, root, info, flag, s, skill) end

    local punchAge = hurtNow and s.punchAt and not s.item and not s.isSkill and now - s.punchAt
    if punchAge and punchAge > 0.15 and punchAge < 0.27 and apart > punchRange(s.form) - 1 and apart < 40 and threatens(root, 40, 5) then
        punchReach[s.form] = apart + 2
        log("   %s punch can hit from %.0f studs", s.form, apart)
    end
    if hurtNow and s.skillAt and s.isSkill and not s.hitMe and not s.start and now - s.skillAt < 0.9 then
        s.hitMe = true
        if sureSig(s) then learnHit(s.sig, now - s.skillAt) end
        if s.sig and s.dueDist and s.dueDist + 3 > reachOf(s.sig) then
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
    elseif held then swing = held >= windupFor(s.moveset) - PUNCH_LEAD and held < windupFor(s.moveset) end
    if active and skill then
        local close, dist = threatens(root, reachOf(s.sig), s.sig == "Chase" and 2 or nil)
        if close and tryEye(s.sig, c.Name, dist) then
            s.pressed = true
            eye.sig, eye.skillAt, eye.track = sureSig(s), s.skillAt, s
        elseif on.counter and not s.pressed and not s.told and dist < 30 and now - s.skillAt > s.due + 0.1 then
            s.told = true
            log("skipped %s by %s, dist %.1f%s", s.sig, c.Name, dist, close and "" or ": too far or facing away")
        end
    elseif active and swing then

        local range = punchReach[s.form] and punchReach[s.form] - 2.5 or PUNCH_RANGE
        if s.item then range = held >= CHARGE_AT and CHARGE_RANGE or ITEM_RANGE end
        local close, dist = threatens(root, range, not s.item and 5 or nil)
        if close then tryEye(s.item and s.moveset or "punch", c.Name, dist) end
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

    if not s.start then return needFree end
    held = now - s.start
    if lastM1 ~= s.m1 then
        if held >= 0.08 and held <= (s.item and 0.6 or 0.235) then learn(windups, s.moveset, held, 9) end
        if press and press.id == c.Address and not press.isSkill and not press.hitAt then press.hitAt = lastM1 end
        s.start = nil
    elseif held > (s.item and 3 or 0.8) or (not flag and held > 0.05) then s.start = nil
    elseif dodging and not s.used and not press then
        local expected = s.start + windupFor(s.moveset)

        if now >= expected - lead and (now > expected or not stuck()) then
            s.used = true
            local close, dist = threatens(root, swingRange, not s.item and 5 or nil)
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
    if holding and now >= releaseAt then release() end
    if eyeKeyUp and now >= eyeKeyUp then releaseEye() end
    local front = isrbxactive()
    if front ~= focused then focused = front log(front and "Roblox is in front again" or "paused: Roblox is not the front window") end
    if not front then release() releaseEye() return end

    if menu.pressed("unload") then _G.AD_STOP() return end
    for _, id in ipairs({ "dodge", "counter", "sword" }) do if menu.pressed(id) then flip(id) end end
    if menu.pressed("hide") then menu.toggle() end

    me = lp.Character
    myRoot = me and me:FindFirstChild("HumanoidRootPart")
    local hum = me and me:FindFirstChild("Humanoid")
    if not myRoot or not hum then release() releaseEye() press, eye, swordTry = nil, nil, nil return end
    myPos, health, myInfo = myRoot.Position, hum.Health, me:FindFirstChild("Info")
    judgePress()
    judgeEye()
    judgeSword()
    inDomain = has(myInfo, "DomainTag")
    if shrineAt and not inDomain and now - shrineAt > 2.5 then
        shrineAt = nil
        if slashes > 0 then log("Shrine over: %d slashes, %.0f damage", slashes, slashDamage) end
    end
    local lost = lastHealth and lastHealth - health or 0
    hurtNow = not inDomain and lost > 0.5
    lastHealth = health

    local moveset = health > 0 and me:GetAttribute("Moveset")
    local active, swordless = moveset == "Charles", moveset == "Haruta" and on.sword and has(myInfo, "Sword")
    if active or swordless then
        local name, dist, eta = incoming()
        if name and active then tryEye("thrown " .. name, "someone", dist)
        elseif name and eta < 0.12 then swordPress("thrown " .. name, dist) end
    end

    local eyeBusy, needFree = eye and (not eye.started or now - eye.started < 0.6 or has(myInfo, "InSkill")), false
    for _, c in ipairs(workspace.Characters:GetChildren()) do
        local root = enemyRoot(c)
        if root and (root.Position - myPos).Magnitude < 60 and watch(c, root, active, swordless, eyeBusy) then needFree = true end
    end
    shrineBlock(active and on.dodge, needFree, lost)
end

_G.AD_STOP = function()
    if not running then return end
    running = false
    release()
    releaseEye()
    if conn then pcall(function() conn:Disconnect() end) end
    menu.remove()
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
