-- Reads the item files of ox_inventory (data/items.lua, data/weapons.lua) and QBCore (qb-core/shared/items.lua) for an import.
-- The Lua in such a file is never run: this reads only the tables, texts and numbers in it.
LuaItems = {}

local CODE = {} -- stands for a function or anything else that only means something when it runs
local MAX_BYTES, MAX_DEPTH = 1000000, 40
local ESCAPES = { n = '\n', t = '\t', r = '\r', a = '\a', b = '\b', f = '\f', v = '\v', ['\n'] = '\n' }

---------------------------------------------------------------- tokens
local function unescape(s)
    if not s:find('\\', 1, true) then return s end
    s = s:gsub('\\z%s*', '')
    return (s:gsub('\\(x?)(.)(%x?%x?)', function(x, c, rest)
        if x == 'x' then return string.char(tonumber(c .. rest:sub(1, 1), 16) or 63) .. rest:sub(2) end
        local digits = (c .. rest):match('^%d%d?%d?')
        if digits then return string.char(math.min(tonumber(digits), 255)) .. (c .. rest):sub(#digits + 1) end
        return (ESCAPES[c] or c) .. rest
    end))
end

-- A list of { kind, value, line }: kind is 'text', 'number', 'name' or the sign itself.
local function tokenize(src)
    local out, i, line = {}, 1, 1
    local function add(kind, value) out[#out + 1] = { kind = kind, value = value, line = line } end
    local function skip(to)
        for _ in src:sub(i, to):gmatch('\n') do line = line + 1 end
        i = to + 1
    end
    while i <= #src do
        local c = src:sub(i, i)
        local comment = src:sub(i, i + 1) == '--'
        local eq = src:match('^%[(=*)%[', comment and i + 2 or i)
        if c:find('%s') then
            skip(select(2, src:find('^%s+', i)))
        elseif eq then
            local from = i + (comment and 2 or 0) + #eq + 2
            local s, e = src:find(']' .. eq .. ']', from, true)
            if not s then error({ line = line }) end
            if not comment then add('text', (src:sub(from, s - 1):gsub('^\r?\n', ''))) end
            skip(e)
        elseif comment then
            i = (src:find('\n', i, true) or #src + 1)
        elseif c == '"' or c == "'" or c == '`' then
            local e = i + 1
            while true do
                e = src:find('[\\\n' .. c .. ']', e)
                local hit = e and src:sub(e, e)
                if not hit or hit == '\n' then error({ line = line }) end
                if hit == c then break end
                e = e + 2
            end
            add('text', unescape(src:sub(i + 1, e - 1)))
            skip(e)
        elseif src:find('^%.?%d', i) then
            local s = src:match('^0[xX]%x+', i) or src:match('^%d*%.?%d*[eE][+-]?%d+', i) or src:match('^%d*%.?%d*', i)
            add('number', tonumber(s))
            i = i + #s
        elseif c:find('[%a_]') then
            local s = src:match('^[%w_]+', i)
            add('name', s)
            i = i + #s
        else
            local s = src:match('^%.%.%.?', i) or src:match('^[=~<>]=', i) or c
            add(s)
            i = i + #s
        end
    end
    add('end of file')
    return out
end

---------------------------------------------------------------- tables
local CLOSER = { ['('] = ')', ['{'] = '}', ['['] = ']' }
local VECTORS = { vec3 = true, vector3 = true, vec = true, vec4 = true, vector4 = true, vec2 = true, vector2 = true }

local function parser(tokens)
    local P, at = {}, 1
    local function kind(n) local t = tokens[at + (n or 0)] return t and t.kind end
    local function isName(v) return kind() == 'name' and tokens[at].value == v end
    local function fail() error({ line = tokens[math.min(at, #tokens)].line }) end
    local function take(k)
        if kind() ~= k then fail() end
        at = at + 1
        return tokens[at - 1].value
    end

    -- Skips from an opening sign up to its closing one.
    local function skipGroup()
        local stack = {}
        repeat
            local k = kind()
            if CLOSER[k] then stack[#stack + 1] = CLOSER[k]
            elseif k == stack[#stack] then stack[#stack] = nil
            elseif k == 'end of file' or k == ')' or k == '}' or k == ']' then fail() end
            at = at + 1
        until #stack == 0
    end

    -- Skips a function up to its own 'end'. 'while' and 'for' are counted by their 'do'.
    local function skipFunction()
        local open = 0
        repeat
            if kind() == 'end of file' then fail() end
            if kind() == 'name' then
                local v = tokens[at].value
                if v == 'function' or v == 'if' or v == 'do' or v == 'repeat' then open = open + 1
                elseif v == 'end' or v == 'until' then open = open - 1 end
            end
            at = at + 1
        until open == 0
    end

    -- Skips what follows a variable or a call, such as Config.Something or locale('water'). Returns whether there was any.
    local function called()
        local from = at
        while true do
            local n = kind()
            if n == '.' or n == ':' then at = at + 1 take('name')
            elseif CLOSER[n] then skipGroup()
            elseif n == 'text' then at = at + 1
            else return at > from end
        end
    end

    local value, fields

    local function single(depth)
        if depth > MAX_DEPTH then fail() end
        local k = kind()
        if k == 'text' or k == 'number' then return take(k) end
        if k == '{' then
            at = at + 1
            return fields('}', depth + 1)
        end
        if k == '-' then
            at = at + 1
            local v = single(depth + 1)
            return type(v) == 'number' and -v or CODE
        end
        if k == '(' then
            at = at + 1
            local v = value(depth + 1)
            take(')')
            return called() and CODE or v
        end
        if k ~= 'name' then fail() end
        if isName('function') then skipFunction() return CODE end
        local name = take('name')
        if name == 'true' then return true elseif name == 'false' then return false elseif name == 'nil' then return nil end
        if name == 'not' then value(depth + 1) return CODE end
        if VECTORS[name] and kind() == '(' then
            at = at + 1
            local v = fields(')', depth + 1)
            if type(v[1]) == 'number' and type(v[2]) == 'number' and type(v[3]) == 'number' then return { x = v[1], y = v[2], z = v[3] } end
            return CODE
        end
        called()
        return CODE
    end

    local function product(depth)
        local v = single(depth)
        while kind() == '*' or kind() == '/' do
            local op = kind()
            at = at + 1
            local w = single(depth)
            if type(v) ~= 'number' or type(w) ~= 'number' then v = CODE elseif op == '*' then v = v * w else v = w ~= 0 and v / w or CODE end
        end
        return v
    end

    function value(depth)
        local v = product(depth)
        while kind() == '+' or kind() == '-' or kind() == '..' do
            local op = kind()
            at = at + 1
            local w = product(depth)
            if op == '..' then v = v ~= CODE and w ~= CODE and type(v) ~= 'table' and type(w) ~= 'table' and tostring(v) .. tostring(w) or CODE
            elseif type(v) ~= 'number' or type(w) ~= 'number' then v = CODE
            else v = op == '+' and v + w or v - w end
        end
        -- Comparisons, and, or: only running it would tell.
        while kind() == '==' or kind() == '~=' or kind() == '<' or kind() == '>' or kind() == '<=' or kind() == '>=' or isName('and') or isName('or') do
            at = at + 1
            product(depth)
            v = CODE
        end
        return v
    end

    -- The inside of a table, up to and including its closing sign.
    function fields(closer, depth)
        local out, n = {}, 0
        while kind() ~= closer do
            local key
            if kind() == '[' then
                at = at + 1
                key = value(depth)
                take(']')
                take('=')
            elseif kind() == 'name' and kind(1) == '=' then
                key = take('name')
                at = at + 1
            else
                n = n + 1
                key = n
            end
            local v = value(depth)
            if key ~= nil and key ~= CODE and type(key) ~= 'table' and key == key then out[key] = v end
            if kind() == ',' or kind() == ';' then at = at + 1 elseif kind() ~= closer then fail() end
        end
        at = at + 1
        return out
    end

    -- Finds 'return {', 'Items = {', or lines such as ['water'] = { ... } without a table around them.
    function P.file()
        local depth, weapons = 0, false
        for i, t in ipairs(tokens) do
            local k, a, b = t.kind, tokens[i + 1], tokens[i + 2]
            if depth == 0 and k == 'name' and a then
                if t.value == 'return' and a.kind == '{' then at = i + 2 return fields('}', 1) end
                if a.kind == '=' and b and b.kind == '{' and i > 1 then
                    if t.value:lower() == 'items' then at = i + 3 return fields('}', 1) end
                    if t.value == 'Weapons' then weapons = true end
                end
            end
            if CLOSER[k] then depth = depth + 1 elseif k == '}' or k == ')' or k == ']' then depth = depth - 1 end
        end
        if weapons then return nil, 'this file has no items: use qb-core/shared/items.lua, the weapons are in it too' end
        at = 1
        if kind() == '{' then at = 2 return fields('}', 1) end
        if kind() == '[' or (kind() == 'name' and kind(1) == '=' and kind(2) == '{') then return fields('end of file', 1) end
        return nil, 'there are no items in it'
    end
    return P
end

---------------------------------------------------------------- translation
local function set(text)
    local out = {}
    for w in text:gmatch('%S+') do out[w] = true end
    return out
end

-- Needs its own rules in rsg-anticheat, or is no weapon at all.
local UNSUPPORTED = set('UNARMED SNOWLAUNCHER BALL BZGAS COMPACTLAUNCHER EMPLAUNCHER FIREEXTINGUISHER FIREWORK FLARE FLAREGUN GRENADE GRENADELAUNCHER '
    .. 'GRENADELAUNCHER_SMOKE HAZARDCAN METALDETECTOR HOMINGLAUNCHER FERTILIZERCAN MINIGUN MOLOTOV PETROLCAN PIPEBOMB PROXMINE RAILGUN RAILGUNXM3 RAYCARBINE '
    .. 'RAYPISTOL RAYMINIGUN REMOTESNIPER RPG SMOKEGRENADE SNOWBALL STICKYBOMB TEARGAS HANDCUFFS')
local UNSUPPORTED_AMMO = set('ammo-firework ammo-flare ammo-grenade ammo-laser ammo-railgun ammo-rocket ammo-emp emp_ammo')

-- Rounds per reload: neither framework writes them down. Weapons that are not listed go by their ammo.
local CLIPS = { REVOLVER = 6, REVOLVER_MK2 = 6, DOUBLEACTION = 6, NAVYREVOLVER = 6, MARKSMANPISTOL = 1, GADGETPISTOL = 1, SNSPISTOL = 6, SNSPISTOL_MK2 = 6,
    VINTAGEPISTOL = 7, HEAVYPISTOL = 18, PISTOL50 = 9, APPISTOL = 18, MICROSMG = 16, MINISMG = 20, MACHINEPISTOL = 12, DBSHOTGUN = 2, COMBATSHOTGUN = 6,
    HEAVYSHOTGUN = 6, AUTOSHOTGUN = 10, MUSKET = 1, HEAVYSNIPER = 6, HEAVYSNIPER_MK2 = 6, MARKSMANRIFLE = 8, MARKSMANRIFLE_MK2 = 8, PRECISIONRIFLE = 1,
    MG = 54, COMBATMG = 100, COMBATMG_MK2 = 100, GUSENBERG = 30, ASSAULTRIFLE = 30, ASSAULTRIFLE_MK2 = 30, COMPACTRIFLE = 30 }

-- Their ammo -> the item rsg-inventory already has for it (used when that item exists), and the rounds per reload.
local OX_AMMO = { ['ammo-9'] = 'ammo_9', ['ammo-45'] = 'ammo_45', ['ammo-shotgun'] = 'ammo_shell', ['ammo-rifle'] = 'ammo_556', ['ammo-rifle2'] = 'ammo_rifle' }
local OX_CLIPS = { ['ammo-shotgun'] = 8, ['ammo-rifle'] = 30, ['ammo-rifle2'] = 30, ['ammo-sniper'] = 10, ['ammo-heavysniper'] = 6, ['ammo-musket'] = 1 }
local QB_AMMO = {
    AMMO_PISTOL = { item = 'pistol_ammo', ours = 'ammo_9', clip = 12 }, AMMO_SMG = { item = 'smg_ammo', ours = 'ammo_9', clip = 30 },
    AMMO_SHOTGUN = { item = 'shotgun_ammo', ours = 'ammo_shell', clip = 8 }, AMMO_RIFLE = { item = 'rifle_ammo', ours = 'ammo_556', clip = 30 },
    AMMO_MG = { item = 'mg_ammo', ours = 'ammo_rifle', clip = 100 }, AMMO_SNIPER = { item = 'snp_ammo', ours = 'ammo_rifle', clip = 10 },
}
local QB_AMMO_ITEMS = {}
for _, a in pairs(QB_AMMO) do QB_AMMO_ITEMS[a.item] = a.ours end

local MONEY = set('money cash black_money')
-- The names ox_inventory has for its own animation and prop.
local OX_ANIMS = { eating = { dict = 'mp_player_inteat@burger', clip = 'mp_player_int_eat_burger_fp' } }
local OX_PROPS = { burger = { model = 'prop_cs_burger_01', pos = { x = 0.02, y = 0.02, z = -0.02 }, rot = { x = 0.0, y = 0.0, z = 0.0 } } }

local function str(v) if type(v) == 'string' and v ~= '' then return v end end
local function whole(v) if type(v) == 'number' and v == v and v >= 0 and v < 2000000000 then return math.floor(v + 0.5) end end
local function tbl(v) return type(v) == 'table' and v ~= CODE and v or {} end

-- A picture that is already here under the name of the item wins. Otherwise the name of theirs, so their pictures can be copied in.
local function picture(name, image)
    if LoadResourceFile(GetCurrentResourceName(), 'html/images/' .. name .. '.webp') then return nil end
    image = str(image) or name
    if image:find('^https?://') or image:find('%.%w+$') then return image end
    return image .. '.png'
end

-- The fields both have. guess lists what the file did not say: an item that exists keeps its own.
local function base(name, src, single)
    local weight = whole(src.weight)
    local def = {
        label = str(src.label) or name, weight = weight or 0, stack = single and 1 or 100, description = str(src.description),
        degrade = type(src.degrade) == 'number' and src.degrade >= 1 and whole(src.degrade) or nil,
    }
    return { name = name, def = def, guess = { weight = not weight or nil, stack = not single or nil }, noWeight = not weight or nil }
end

local function weapon(it, ammo, clip, wear)
    local hash = it.name:upper()
    local short = hash:gsub('^WEAPON_', '')
    it.def.weapon = { hash = hash }
    it.def.stack = 1
    if ammo then
        it.def.weapon.ammo, it.def.weapon.clip = ammo, CLIPS[short] or clip or 12
        it.def.weapon.wear = type(wear) == 'number' and wear or 0.05
    end
    return it
end

local function unsupported(name) return UNSUPPORTED[name:upper():gsub('^WEAPON_', '')] end
local NOT_HERE = 'thrown weapons, launchers and special weapons are not supported'

local function oxUse(client, consume)
    local status = tbl(client.status)
    local use = {}
    for _, need in ipairs({ 'hunger', 'thirst' }) do
        local v = status[need]
        if type(v) == 'number' and v > 0 then use[need] = math.max(1, math.min(100, math.floor(v / 10000 + 0.5))) end -- theirs goes to 1,000,000
    end
    if not next(use) then return nil end
    use.time = whole(client.usetime) or 2500
    if type(consume) == 'number' and consume >= 0 and consume ~= 1 then use.consume = consume end
    local anim = type(client.anim) == 'string' and OX_ANIMS[client.anim] or tbl(client.anim)
    if str(anim.dict) and str(anim.clip) then use.anim = { anim.dict, anim.clip, whole(anim.flag) or 49 } end
    local prop = type(client.prop) == 'string' and OX_PROPS[client.prop] or tbl(client.prop)
    if prop[1] then prop = tbl(prop[1]) end
    if str(prop.model) then
        use.prop = { model = prop.model, bone = whole(prop.bone) or 60309, pos = tbl(prop.pos).x and prop.pos or nil, rot = tbl(prop.rot).x and prop.rot or nil }
    end
    return use
end

local function oxItem(name, src)
    local client, server = tbl(src.client), tbl(src.server)
    local it = base(name, src, src.stack == false)
    if type(src.close) == 'boolean' then it.def.close = src.close end
    it.def.use = oxUse(client, src.consume)
    it.def.image = picture(name, client.image)
    it.code = (next(server) or client.export or client.event or src.buttons or src.export or (not it.def.use and (client.usetime or client.anim))) and true or nil
    for _, v in pairs(client) do if v == CODE then it.code = true end end
    return it
end

local function oxWeapon(key, src)
    if unsupported(key) then return { name = key, reason = NOT_HERE } end
    local it = base(key:lower(), src, true)
    it.def.image = picture(it.name, tbl(src.client).image or key .. '.png')
    local ammo = str(src.ammoname)
    local ours = ammo and OX_AMMO[ammo]
    return weapon(it, ours and Items[ours] and ours or ammo, OX_CLIPS[ammo], src.durability)
end

local function oxAmmo(name, src)
    local ours = OX_AMMO[name]
    if UNSUPPORTED_AMMO[name] then return { name = name, reason = NOT_HERE } end
    if ours and Items[ours] then return { name = name, reason = ('the weapons use your %s instead'):format(ours) } end
    local it = base(name, src, false)
    it.def.stack = 250
    it.def.image = picture(name, tbl(src.client).image)
    return it
end

local function qbItem(name, src)
    if UNSUPPORTED_AMMO[name] then return { name = name, reason = NOT_HERE } end
    local ours = QB_AMMO_ITEMS[name]
    if ours and Items[ours] then return { name = name, reason = ('the weapons use your %s instead'):format(ours) } end
    if src.type == 'weapon' and name:lower():find('^weapon_') then
        if unsupported(name) then return { name = name, reason = NOT_HERE } end
        local it = base(name:lower(), src, true)
        it.def.image = picture(it.name, src.image)
        local ammo = QB_AMMO[src.ammotype]
        return weapon(it, ammo and (Items[ammo.ours] and ammo.ours or ammo.item), ammo and ammo.clip)
    end
    local it = base(name, src, src.unique == true)
    it.def.image = picture(name, src.image)
    if type(src.shouldClose) == 'boolean' then it.def.close = src.shouldClose end
    it.code = src.useable == true and not ours or nil
    if ours then it.def.stack = 250 end
    return it
end

local function isQb(src) return src.type == 'item' or src.type == 'weapon' or src.useable ~= nil or src.unique ~= nil end

-- Returns a list of { name, def, guess, noWeight, code } or { name, reason }, and 'ox' or 'qb'. Or nil and the reason.
function LuaItems.read(text)
    if #text > MAX_BYTES then return nil, 'a Lua file can be 1 MB at most' end
    local ok, data, reason = pcall(function() return parser(tokenize(text)).file() end)
    if not ok then
        if type(data) ~= 'table' then error(data, 0) end
        return nil, ('this cannot be read, there is a mistake near line %d'):format(data.line)
    end
    if not data then return nil, reason end

    local list, qb = {}, 0
    local function each(items, read)
        for key, src in pairs(tbl(items)) do
            if type(src) ~= 'table' or src == CODE then
                list[#list + 1] = { name = tostring(key), reason = 'it is not a table with a label' }
            else
                local name = type(key) == 'string' and key or str(src.name) or tostring(key)
                if MONEY[name:lower()] then list[#list + 1] = { name = name, reason = 'your own money items are kept' }
                else list[#list + 1] = read(name, src) end
            end
        end
    end
    if type(data.Weapons) == 'table' and not data.Weapons.label then
        each(data.Weapons, oxWeapon)
        each(data.Ammo, oxAmmo)
        each(data.Components, function(name) return { name = name, reason = 'attachments fit one kind of weapon here: make them in the admin menu' } end)
    else
        each(data, function(name, src)
            if isQb(src) then qb = qb + 1 return qbItem(name, src) end
            return oxItem(name, src)
        end)
    end
    if #list == 0 then return nil, 'there are no items in it' end
    return list, qb > 0 and 'qb' or 'ox'
end
