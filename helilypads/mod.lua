-- Helilypads
-- Teleport pads you build yourself.
--  * Find the Helilypad Blueprints (in the dreaming, at the bottom of the stairs
--    on the little island past the nursery's nexus gate) and give them to Hopert
--    (the Carpenter): "I found some blueprints!".
--  * He then sells the Helilypad (Marshfly x5, Orchard Bee x5, Frosted Weevil
--    x5) and gives out Helilypad Remotes for free.
--  * Place a Helilypad anywhere, indoors too. Open it to rename it.
--  * Open a Remote (equip and use it, or right click / right stick on it): put in a
--    Mirror Shard (filled in for you from your bag or backpacks) and a frog, then pick a
--    pad. The shard and frog are used up and you're taken there - into the
--    dreaming or the waking world if that's where the pad is.
--
-- Saves: placed pads are saved disguised as a Multicrate (so the save still
-- loads with the mod off) and turned back into pads when the mod loads.
-- The Remote's window is never saved; anything left in it goes back to you.

local PAD = 'tt_helilypad'
local REMOTE = 'tt_heliremote'
local BLUEPRINT = 'tt_heliblueprint'
local UNLOCK = 'tt_heli'              -- Hopert's unlock key (saved with him)
local CHAT_KEY = 'npc1_tt_heli'       -- dialogue option + chat lines
local CHAT_ACTION = 'chattt_heli'     -- the game turns this into CHAT_KEY
local SHARD = 'flora4'                -- Mirror Shards
local NAME_MAX = 20

-- where the blueprints lie: in the dreaming, at the bottom of the stairs on
-- the small island the nexus gate (link 101, gate 7371,4674) takes you to
local BP_X, BP_Y, BP_LAYER = 7384, 4748, 0 -- (chest's top-left)

-- Remote window layout
local RW, RH = 160, 112
local SHARD_SLOT = { 8, 22 }
local FROG_SLOT = { 8, 58 }
local LIST_X, LIST_Y = 36, 16
local ROW_W, ROW_H, ROW_STEP, ROWS = 118, 12, 13, 6
local PAGE_Y = LIST_Y + ROWS * ROW_STEP + 1

-- Helilypad window layout
local PW, PH = 124, 50
local NAME_X, NAME_Y, NAME_W, NAME_H = 6, 18, 112, 14

game.helilypads = game.helilypads or {}
local S = game.helilypads

local function isActive()
  if S.mod_id == nil or game.g.mods == nil then return true end
  for m = 1, #game.g.mods do
    local mod = game.g.mods[m]
    if mod.id == S.mod_id or ('mods/' .. tostring(mod.id)) == S.mod_id then
      return mod.active ~= false
    end
  end
  return true
end

local function textW(label)
  local ok, w = pcall(function() return tn.internals.font_char_active:getWidth(label) - 1 end)
  if ok then return w end
  return #label * 5
end

local function npc1()
  return game.g.npc1
end

local function unlocked()
  local n = npc1()
  return n ~= nil and n.props and n.props.unlocks and n.props.unlocks[UNLOCK] == true
end

local function toast(text)
  S.toast = { text = text, t = 5 }
end

-------------------------------------------------------------------------------
-- sprites
-------------------------------------------------------------------------------

local function buildSprites()
  if tn.internals.sprites['sp_' .. PAD] then return true end
  local base = tn.internals.sprites['sp_zen18']          -- the Stone Lilypad
  local base_item = tn.internals.sprites['sp_zen18_item']
  local bp = tn.internals.sprites['sp_blueprint1_item']
  if not (base and base_item and bp) then return false end
  local c = love.graphics.newCanvas(16 * 6 + ROW_W * 2 + NAME_W * 2, 16)
  c:setFilter('nearest', 'nearest')
  love.graphics.push('all')
  love.graphics.setCanvas(c)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setShader()
  local function px(x, y, r, g, b)
    love.graphics.setColor(r / 255, g / 255, b / 255, 1)
    love.graphics.rectangle('fill', x, y, 1, 1)
  end
  local function art(rows, ox, oy, col)
    for y, row in ipairs(rows) do
      for x = 1, #row do
        local c = col[row:sub(x, x)]
        if c then px(ox + x - 1, oy + y - 1, c[1], c[2], c[3]) end
      end
    end
  end
  -- a dragonfly perched on the pad, wings raised (side view, head left)
  local FLY = {
    '.o...o....',
    '.co.oc....',
    '.cc.cc....',
    '..ccc.....',
    'hhbrbbrbbb',
    '.o.o......',
  }
  local FCOL = { o = { 31, 38, 37 }, c = { 200, 232, 236 }, h = { 35, 158, 154 }, b = { 32, 48, 54 }, r = { 204, 102, 119 } }
  -- a teal H on a light teal square, in the middle of the pad ('.' = the pad's
  -- black outline/notch showing through)
  local HSQ = {
    'qqqqqq',
    'qTqqTq',
    'qTTT..',
    'qTqqTq',
    'qqqqqq',
  }
  local HCOL = { q = { 150, 220, 205 }, T = { 35, 158, 154 } }
  -- world pad + item icon: the Stone Lilypad with the dragonfly on it, 2 frames each
  for f = 1, 2 do
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(base.texture, base.frames[1], (f - 1) * 16, 0)
    art(HSQ, (f - 1) * 16 + 5, 6, HCOL)
    art(FLY, (f - 1) * 16 + 2, 2, FCOL)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(base_item.texture, base_item.frames[math.min(f, #base_item.frames)], 32 + (f - 1) * 16, 0)
    art(HSQ, 32 + (f - 1) * 16 + 5, 6, HCOL)
    art(FLY, 32 + (f - 1) * 16 + 2, 2, FCOL)
  end
  -- remote: a little standing stone with a Mirror Shard set on top, 2 frames
  local REM = {
    '................',
    '.......oo.......',
    '......oPPo......',
    '.....oPPpPo.....',
    '......opPo......',
    '.....ooDDoo.....',
    '....oLLLLMMo....',
    '....oLMMMMDo....',
    '....oLMtTMDo....',
    '....oLMTtMDo....',
    '....oLMMMMDo....',
    '....oLggMMDo....',
    '...oLggGMMDDo...',
    '...oMGGMMDDDo...',
    '....ooooooooo...',
    '................',
  }
  local COL = { o = { 31, 38, 37 }, L = { 156, 184, 173 }, M = { 132, 161, 155 }, D = { 96, 128, 124 },
    g = { 101, 161, 121 }, G = { 79, 125, 105 }, p = { 150, 90, 180 }, P = { 225, 170, 240 },
    t = { 31, 184, 168 }, T = { 35, 158, 154 } }
  for f = 1, 2 do art(REM, 64 + (f - 1) * 16, 0, COL) end
  -- remote list row: 2 frames (normal / highlighted)
  local fills = { { 0.20, 0.16, 0.13 }, { 0.32, 0.26, 0.20 } }
  for f = 1, 2 do
    local ox = 96 + (f - 1) * ROW_W
    love.graphics.setColor(0.10, 0.08, 0.06, 1)
    love.graphics.rectangle('fill', ox + 1, 0, ROW_W - 2, ROW_H)
    love.graphics.rectangle('fill', ox, 1, ROW_W, ROW_H - 2)
    love.graphics.setColor(fills[f][1], fills[f][2], fills[f][3], 1)
    love.graphics.rectangle('fill', ox + 1, 1, ROW_W - 2, ROW_H - 2)
  end
  -- name box: 2 frames
  for f = 1, 2 do
    local ox = 96 + ROW_W * 2 + (f - 1) * NAME_W
    love.graphics.setColor(0.10, 0.08, 0.06, 1)
    love.graphics.rectangle('fill', ox, 0, NAME_W, NAME_H)
    love.graphics.setColor(f == 1 and 0.86 or 0.95, f == 1 and 0.80 or 0.90, f == 1 and 0.66 or 0.76, 1)
    love.graphics.rectangle('fill', ox + 1, 1, NAME_W - 2, NAME_H - 2)
  end
  love.graphics.pop()
  tn.internals.textures['helilypads_tex'] = { id = 'helilypads_tex', image = c }
  tn.class.sprite:new('sp_' .. PAD, 'helilypads_tex', 0, 0, 16, 16, 2)
  tn.class.sprite:new('sp_' .. PAD .. '_item', 'helilypads_tex', 32, 0, 16, 16, 2)
  tn.class.sprite:new('sp_' .. REMOTE .. '_item', 'helilypads_tex', 64, 0, 16, 16, 2)
  tn.class.sprite:new('sp_tt_heli_row', 'helilypads_tex', 96, 0, ROW_W, ROW_H, 2)
  tn.class.sprite:new('sp_tt_heli_name', 'helilypads_tex', 96 + ROW_W * 2, 0, NAME_W, NAME_H, 2)
  -- the blueprints use the game's own blueprint picture
  tn.internals.sprites['sp_' .. BLUEPRINT .. '_item'] = bp
  return true
end

-------------------------------------------------------------------------------
-- dictionary, text
-------------------------------------------------------------------------------

local function define()
  local D, L = game.g.dictionary, game.g.locale
  D[PAD] = {
    oid = PAD,
    category = 'travel',
    tools = { 'mouse', 'hammer' },
    hp = { 2, 2 },
    depth = -2,
    placeable = PAD,
    frogspot = { { 3, -5 } },
    ground = { 'grass', 'floor', 'inside', 'water', 'mud' },
    dynamic = true,
    menu = {
      w = PW, h = PH, type = 'sp_menu3',
      slots = {},
      help = { { NAME_X, NAME_Y, NAME_W, NAME_H, 1, 'blue' } },
    },
    antifreeze = true,
    progress = UNLOCK,
    recipe = { 1, { 'critter3', 5 }, { 'critter11', 5 }, { 'critter17', 5 } },
  }
  D[REMOTE] = {
    oid = REMOTE,
    category = 'tools',
    menu = {
      w = RW, h = RH, type = 'sp_menu3',
      slots = {
        { SHARD_SLOT[1], SHARD_SLOT[2], 1, { SHARD } },
        { FROG_SLOT[1], FROG_SLOT[2], 1, { 'frog' } },
      },
      help = {
        { SHARD_SLOT[1], SHARD_SLOT[2], 20, 20, 1, 'blue' },
        { FROG_SLOT[1], FROG_SLOT[2], 20, 20, 2, 'green' },
        { LIST_X, LIST_Y, ROW_W, ROWS * ROW_STEP - 1, 3, 'orange' },
      },
    },
    progress = UNLOCK,
    -- count 0, like the game's bags: a count of 1 makes the game treat the
    -- Remote as a stack (the right stick picks it up instead of opening it)
    recipe = { 0, { '', 0 }, { '', 0 }, { '', 0 } },
    pocket = true,
    singular = true,
  }
  D[BLUEPRINT] = {
    oid = BLUEPRINT,
    category = 'trading',
    key = true,
    singular = true,
    machines = { 'npc1' },
  }
  L[PAD .. '_name'] = 'Helilypad'
  L[PAD .. '_tooltip'] = 'A teleport pad. Open it to rename it, then use a Helilypad Remote to travel here from anywhere.'
  L[PAD .. '_help1'] = 'Its name: select it and type to rename'
  L[REMOTE .. '_name'] = 'Helilypad Remote'
  L[REMOTE .. '_tooltip'] = 'Teleports you to any of your Helilypads, for a Mirror Shard and a frog each trip. Equip and use or <sp_key_mouseright> to open.'
  L[REMOTE .. '_help1'] = 'A Mirror Shard (filled in for you from your bag or backpacks)'
  L[REMOTE .. '_help2'] = 'Any frog'
  L[REMOTE .. '_help3'] = 'Pick a Helilypad to go there'
  L[BLUEPRINT .. '_name'] = 'Helilypad Blueprints'
  L[BLUEPRINT .. '_tooltip'] = 'Plans for a teleporting lilypad. Hopert the Carpenter would know what to do with these.'
  L[CHAT_KEY] = 'I found some blueprints!'
  L[CHAT_KEY .. '_1'] = "Helilypads?! A lilypad that whisks a frog to any other Helilypad, even into the dreaming. I've never seen anything like it!"
  L[CHAT_KEY .. '_2'] = "I'll make them for you, and the remotes are free. Each trip takes a Mirror Shard and a frog to power it."
end

-------------------------------------------------------------------------------
-- shop (shared row helper with Hatchery Pond / Storage Crates)
-------------------------------------------------------------------------------

local function shopAdd(oid)
  local npc = game.g.npc1
  if npc == nil or npc.menu == nil or npc.props == nil or npc.props.stock_ui == nil or game.class.ui_shop == nil then return false end
  npc.tt_extra = npc.tt_extra or {}
  if npc.tt_extra[oid] then return true end
  local n = #npc.props.stock_ui
  local col, row = n % 6, math.floor(n / 6)
  local ui = game.class.ui_shop:new(8 + col * 19, 78 + row * 19, npc.menu, oid)
  table.insert(npc.props.stock_ui, ui)
  npc.tt_extra[oid] = true
  npc.tt_base_h = npc.tt_base_h or npc.menu.h
  npc.tt_rows = math.ceil(#npc.props.stock_ui / 6)
  npc.menu:resize(npc.menu.w, npc.tt_base_h + 19 * (npc.tt_rows - 4))
  if not npc.tt_draw then
    local orig = npc.menu.scripts.draw
    npc.menu.scripts.draw = function(menu, mx, my, bg)
      if bg == true and (npc.tt_rows or 4) > 4 then
        tn.draw.slice('sp_npc_bg', 1, mx + 6, my + 16, 113, 135 + 19 * (npc.tt_rows - 4))
      end
      return orig(menu, mx, my, bg)
    end
    npc.tt_draw = true
  end
  return true
end

local function mudcowOn()
  for _, m in ipairs(game.g.mods or {}) do
    if m.title == 'Mudcow Core' and m.active == true then return true end
  end
  return false
end

local function patchShop()
  if mudcowOn() then
    game.g.mudcow = game.g.mudcow or {}
    game.g.mudcow.shops = game.g.mudcow.shops or {}
    if game.g.mudcow.shops['tintans_helilypads'] == nil then
      -- always listed: the items' progress key (UNLOCK) keeps them locked in
      -- Mudcow's shop until the blueprints are handed in, like vanilla blueprints
      game.g.mudcow.shops['tintans_helilypads'] = function(api)
        api.add('hopert', 'machine', { item = PAD, craft = { { 'critter3', 5 }, { 'critter11', 5 }, { 'critter17', 5 } } })
        api.add('hopert', 'tool', { item = REMOTE, craft = {} })
      end
    end
    return
  end
  pcall(shopAdd, PAD)
  pcall(shopAdd, REMOTE)
end

-------------------------------------------------------------------------------
-- the blueprints and handing them in
-------------------------------------------------------------------------------

local function playerSlots()
  local p = game.g.player
  local out = {}
  if p == nil then return out end
  for _, m in ipairs({ p.menu, p.minimenu }) do
    if m and m.slots then
      for _, s in ipairs(m.slots) do out[#out + 1] = s end
    end
  end
  return out
end

local function hasBlueprint()
  for _, s in ipairs(playerSlots()) do
    if s.props.item == BLUEPRINT then return true end
  end
  return false
end

-- the blueprints are in one of the game's own treasure chests (stonechest1, like
-- the real blueprints): open it and you get the game's "new discovery" pop-up
local function spawnChest()
  if S.chest and not S.chest.destroyed then return end
  if unlocked() or hasBlueprint() or S.bp_taken then return end
  local def = game.g.dictionary.stonechest1
  if def == nil or game.class.stonechest == nil then return end
  local chest = game.class.stonechest:new(BP_X, BP_Y, def, BP_LAYER)
  chest.props.treasure = BLUEPRINT
  chest.props.uuid = 'tt_heli_chest'
  chest.props.dream_only = true
  chest.props.awake_only = false
  chest.visible = game.g.world == 'dream'
  chest.disabled = game.g.world ~= 'dream'
  chest.scripts.save = nil -- never saved: it's put back each time the game loads
  S.chest = chest
end

local function stepBlueprint()
  if unlocked() then return end
  if S.chest and S.chest.props.open and not S.bp_taken and hasBlueprint() then
    S.bp_taken = true
    toast('Take the Helilypad Blueprints to Hopert the Carpenter.')
  end
  spawnChest()
end

local function patchNpc()
  local n = npc1()
  if n == nil or n.scripts == nil or n.heli_patched then return end
  local orig_ta = n.scripts.checkTA
  local orig_done = n.scripts.chatdone
  local orig_next = n.scripts.chatnext
  if not (orig_ta and orig_done and orig_next) then return end
  n.scripts.checkTA = function(self, ...)
    local a, c = orig_ta(self, ...)
    if isActive() and (a == nil or a == '') and not unlocked() and hasBlueprint() then
      return CHAT_KEY, CHAT_ACTION
    end
    return a, c
  end
  n.scripts.chatdone = function(self, key, ...)
    local r = orig_done(self, key, ...)
    if key == CHAT_KEY then
      self.props.unlocks[UNLOCK] = true
      for _, s in ipairs(playerSlots()) do
        if s.props.item == BLUEPRINT then s:call('clear') end
      end
      game.g.audio:call('play', 'chimes1')
    end
    return r
  end
  n.scripts.chatnext = function(self, ...)
    if self.props.chat_key == CHAT_KEY then
      self:call('dialogue')
      return
    end
    return orig_next(self, ...)
  end
  n.heli_patched = true
end

-------------------------------------------------------------------------------
-- saving pads (disguised as a Multicrate)
-------------------------------------------------------------------------------

local BASE_SLOTS = 60

local function disguiseSave(obj)
  if obj == nil or obj.tt_disguised or obj.scripts.save == nil then return end
  local orig = obj.scripts.save
  obj.scripts.save = function(o, ...)
    local d = orig(o, ...)
    if type(d) == 'table' then
      d.data = d.data or {}
      d.data.tt_real = o.oid
      d.oid = 'crate3'
      d.slots = {}
      for s = 1, BASE_SLOTS do d.slots[s] = { item = '', count = 0, stats = {} } end
    end
    return d
  end
  obj.tt_disguised = true
end

local function applyWorld(obj)
  if obj.props.dream_only then
    obj.visible = game.g.world == 'dream'
    obj.disabled = game.g.world ~= 'dream'
  elseif obj.props.awake_only then
    obj.visible = game.g.world == 'awake'
    obj.disabled = game.g.world ~= 'awake'
  end
end

local function restoreDisguised()
  local file = game.g.settings and game.g['file_' .. tostring(game.g.settings.file)]
  if type(file) ~= 'table' or type(file.objs) ~= 'table' then return end
  for _, saved in ipairs(file.objs) do
    local real = type(saved.data) == 'table' and saved.data.tt_real or nil
    if real == PAD and game.class[PAD] and game.g.dictionary[PAD] then
      for _, o in pairs(tn.internals.objs) do
        if o.oid == saved.oid and not o.destroyed and o.x == saved.x and o.y == saved.y
        and o.layer == saved.layer and o.class == 'MENUOBJ' then
          if o.menu and o.menu.is_open then o.menu:close() end
          o:destroy()
          local copy = {}
          for k, v in pairs(saved) do copy[k] = v end
          copy.oid = real
          copy.slots = nil
          local inst = game.class[real]:new(saved.x, saved.y, game.g.dictionary[real], saved.layer)
          inst:call('load', copy)
          applyWorld(inst)
          break
        end
      end
    end
  end
end

-------------------------------------------------------------------------------
-- the Helilypad
-------------------------------------------------------------------------------

local function allPads()
  local list = {}
  for _, o in pairs(tn.internals.objs) do
    if o and o.oid == PAD and not o.destroyed then list[#list + 1] = o end
  end
  table.sort(list, function(a, b)
    local na, nb = string.lower(a.props.tt_name or ''), string.lower(b.props.tt_name or '')
    if na ~= nb then return na < nb end
    if a.x ~= b.x then return a.x < b.x end
    return a.y < b.y
  end)
  return list
end

local function padWorld(pad)
  if pad.props.dream_only then return 'dream' end
  if pad.props.awake_only then return 'awake' end
  return pad.props.tt_world or game.g.world
end

local function cleanName(text)
  text = tostring(text or ''):gsub('[\r\n\t]', '')
  if #text > NAME_MAX then text = text:sub(1, NAME_MAX) end
  return text
end

-- renaming borrows the game's post-it typing: while renaming, the pad's
-- menu points at a stand-in that the game treats as a post-it, so typed
-- letters (and the Steam Deck keyboard) go into its text and the frog
-- doesn't walk off while you type
local function endRename()
  local r = S.renaming
  if r == nil then return end
  S.renaming = nil
  local name = cleanName(r.proxy.props.text)
  if name ~= '' then r.pad.props.tt_name = name end
  if r.pad.menu.inst == r.proxy then r.pad.menu.inst = r.pad end
  if game.g.highlighted_menu == r.pad.menu or game.g.highlighted_menu == nil then
    pcall(love.keyboard.setTextInput, false)
  end
end

local function startRename(pad)
  if S.renaming then endRename() end
  local props = setmetatable({ text = pad.props.tt_name or '' },
    { __index = pad.props, __newindex = pad.props })
  local proxy = setmetatable({ oid = 'postit', props = props }, { __index = pad })
  pad.menu.inst = proxy
  S.renaming = { pad = pad, proxy = proxy }
  pcall(love.keyboard.setTextInput, true)
end

local function stepRename()
  local r = S.renaming
  if r == nil then return end
  local text = r.proxy.props.text or ''
  if text:find('\n') then
    r.proxy.props.text = text
    endRename()
    return
  end
  if #text > NAME_MAX then r.proxy.props.text = text:sub(1, NAME_MAX) end
  if not r.pad.menu.is_open or r.pad.destroyed or game.g.game_state ~= 'GAME' then
    endRename()
  elseif game.g.gamepad == true and game.g.highlighted_ui ~= r.pad.menu.tt_namebox then
    endRename()
  end
end

local function padMenuDraw(menu, mx, my, bg)
  if bg then return end
  local pad = menu.inst
  if S.renaming and S.renaming.proxy == pad then pad = S.renaming.pad end
  if S.renaming and S.renaming.pad.menu == menu then
    -- the game hides a post-it's title, so draw ours the way the game does
    local labelcol = 'label_wood'
    if tn.highlighted.menu == menu.id then labelcol = labelcol .. '_light' end
    tn.draw.text(menu.label or 'HELILYPAD', mx, my + 5, game.g.colors[labelcol], game.g.font_sym, menu.w + 1, 'center')
    tn.draw.sprite('sp_menu_decal1', 1, mx + 5, my + 5)
    tn.draw.sprite('sp_menu_decal1', 2, mx + menu.w - 8, my + 5)
  end
  local world = padWorld(pad) == 'dream' and 'In the dreaming' or 'In the waking world'
  tn.draw.text(world, mx + math.floor((PW - textW(world)) / 2), my + NAME_Y + NAME_H + 1, { 170, 160, 140, 1 })
end

local function makeNameBox(pad)
  local ui = tn.class.ui:new(NAME_X, NAME_Y, 'sp_tt_heli_name', pad.menu, 'tt_heli_name')
  ui.scripts.click = function(self)
    if S.skip_click then S.skip_click = false; return end
    if S.renaming and S.renaming.pad == pad then endRename() else startRename(pad) end
    game.g.audio:call('play', 'click')
  end
  ui.scripts.draw = function(self)
    local sx, sy = self:drawself()
    local editing = S.renaming and S.renaming.pad == pad
    local text = editing and (S.renaming.proxy.props.text or '') or (pad.props.tt_name or '')
    if editing and math.floor(love.timer.getTime() * 2) % 2 == 0 then text = text .. '_' end
    tn.draw.text(text, sx + 4, sy, { 40, 30, 24, 1 })
  end
  ui.scripts.tooltip = function(self)
    if S.renaming and S.renaming.pad == pad then
      return { title = 'Renaming', desc = 'Type a new name. Enter or select it again when done.' }
    end
    local desc = 'Select to rename.'
    if game.g.steamdeck then desc = 'Press A to rename (the keyboard opens).' end
    return { title = pad.props.tt_name or 'Helilypad', desc = desc }
  end
  pad.menu.tt_namebox = ui
  return ui
end

local function makePadClass()
  game.class[PAD] = {
    new = function(self, x, y, def, layer)
      local obj = game.class.mobj:new(x, y, def, layer)
      obj:extend(self)
      local p = game.g.player
      local others = 0
      for _, o in ipairs(allPads()) do if o ~= obj then others = others + 1 end end
      obj:define({
        tt_name = 'Helilypad ' .. tostring(others + 1),
        tt_rid = p and p.props.rid or 0,
        tt_inside = p and p.props.is_inside or false,
        tt_world = game.g.world,
      })
      obj.skeys = { 'tt_name', 'tt_rid', 'tt_inside', 'tt_world' }
      obj.menu.label = 'HELILYPAD'
      obj.menu.scripts.draw = padMenuDraw
      makeNameBox(obj)
      local orig_close = obj.menu.scripts.close
      obj.menu.scripts.close = function(m, ...)
        if S.renaming and S.renaming.pad == obj then endRename() end
        return orig_close(m, ...)
      end
      disguiseSave(obj)
      return obj
    end,
  }
end

-------------------------------------------------------------------------------
-- the Remote's window
-------------------------------------------------------------------------------

local function ready(menu)
  local s1, s2 = menu.slots[1], menu.slots[2]
  return s1.props.item == SHARD and s1.props.count >= 1 and s2.props.item == 'frog'
end

local function canTeleport()
  local p = game.g.player
  if p == nil or game.g.game_state ~= 'GAME' or game.g.cutscene or game.g.transition then return false end
  if p.props.onpad or p.props.on_lift or p.props.is_fishing or p.props.sleeping then return false end
  return true
end

local function returnItems(menu)
  local p = game.g.player
  for i = 1, 2 do
    local s = menu.slots[i]
    if s.props.item ~= '' and p then
      -- keep the count as it is: frogs (and other one-off items) use 0, and a
      -- frog with a count of 1 acts like a stack and breaks when moved
      local count = s.props.count or 0
      local stats = tn.util.copy(s.props.stats or {})
      game.class.item:new(p.x, p.y, s.props.item, count, stats)
      s:call('clear')
    end
  end
end

local function teleport(pad)
  local p = game.g.player
  local target = padWorld(pad)
  local change = target ~= game.g.world
  local tx, ty, layer = pad.x, pad.y, pad.layer -- stand right on the pad
  local rid, inside = pad.props.tt_rid or 0, pad.props.tt_inside or false
  local function go()
    p:call('closeInventory')
    if change then game.world.setWorld(target) end
    p:call('move', tx, ty, layer)
    p.props.is_inside = inside
    p.props.rid = rid
    p.props.region = game.collision.getRegion(p.x, p.y)
    if game.g.rooms and game.g.rooms[rid] then pcall(function() game.g.rooms[rid]:call('allocate') end) end
    for t = 1, #tn.internals.tilemaps do tn.internals.tilemaps[t].force_refresh = true end
    if game.g.gamepad then
      game.g.highlighted_menu = nil
      game.g.highlighted_ui = nil
    end
  end
  game.g.audio:call('play', 'bchime2')
  game.class.transition:new(0, 0, change and 'flash2' or 'flash', go, {})
end

-- the area a pad is in, named like the game's map pages
local function areaName(pad, dream)
  local L = game.g.locale
  if not pad.props.tt_inside and pad.x >= 6400 and pad.y <= 1280 then
    return L['note702_name'] or 'Gateway Nexus'
  end
  local region = 1
  if pad.props.tt_inside then
    local room = pad.props.tt_rid or 0
    if room >= 200 and room < 700 then region = math.floor(room / 100) end
  else
    region = game.collision.getRegion(pad.x, pad.y)
  end
  if region >= 7 then return L['sign_xx_title'] or '???' end
  local idx = region * 2
  if not dream then idx = idx - 1 end
  return L['map' .. idx .. '_name'] or '???'
end

local function makeRow(menu, i)
  local ui = tn.class.ui:new(LIST_X, LIST_Y + (i - 1) * ROW_STEP, 'sp_tt_heli_row', menu, 'tt_heli_row')
  local function pad()
    local list = S.list or {}
    return list[(S.page - 1) * ROWS + i]
  end
  ui.tt_usable = function() return pad() ~= nil end
  ui.scripts.click = function(self)
    local target = pad()
    if target == nil then return end
    if not ready(menu) then
      game.g.audio:call('play', 'error')
      return
    end
    if not canTeleport() then
      game.g.audio:call('play', 'error')
      toast("You can't teleport right now.")
      return
    end
    -- use the shard and the frog, give back anything else, then go
    menu.slots[1]:call('decr', 1)
    menu.slots[2]:call('clear')
    menu:close()
    teleport(target)
  end
  ui.scripts.draw = function(self)
    local target = pad()
    if target == nil then return end
    local sx, sy = self:drawself()
    local on = ready(menu)
    local a = on and 1 or 0.45
    -- waking: a little sun, dreaming: a little moon
    if padWorld(target) == 'dream' then
      love.graphics.setColor(0.70, 0.55, 0.90, a)
      love.graphics.rectangle('fill', sx + 3, sy + 3, 6, 6)
      love.graphics.setColor(0.20, 0.16, 0.13, 1)
      love.graphics.rectangle('fill', sx + 6, sy + 2, 4, 5)
    else
      love.graphics.setColor(0.95, 0.80, 0.35, a)
      love.graphics.rectangle('fill', sx + 3, sy + 3, 6, 6)
    end
    love.graphics.setColor(1, 1, 1, 1)
    local col = on and { 255, 255, 255, 1 } or { 150, 140, 125, 1 }
    tn.draw.text(target.props.tt_name or 'Helilypad', sx + 13, sy - 1, col)
  end
  ui.scripts.tooltip = function(self)
    local target = pad()
    if target == nil then return nil end
    local dream = padWorld(target) == 'dream'
    local where = areaName(target, dream) .. ', ' .. (dream and 'Dreaming' or 'Waking')
    if target.props.tt_inside then where = where .. ' (indoors)' end
    local hint
    if ready(menu) then
      hint = 'Teleport here (uses the Mirror Shard and the frog).'
    else
      hint = 'Put in a Mirror Shard and a frog first.'
    end
    return {
      title = target.props.tt_name or 'Helilypad',
      desc = where,
      extra = { { text = hint, color = game.g.colors.font_lbgrey } },
    }
  end
  return ui
end

local function makePageButton(menu, x, spr, dir)
  local ui = tn.class.ui:new(x, PAGE_Y, spr, menu, 'tt_heli_page')
  ui.tt_usable = function() return #(S.list or {}) > ROWS end
  ui.scripts.click = function(self)
    local pages = math.max(1, math.ceil(#(S.list or {}) / ROWS))
    S.page = math.max(1, math.min(pages, S.page + dir))
    game.g.audio:call('play', 'click')
  end
  ui.scripts.draw = function(self)
    local pages = math.max(1, math.ceil(#(S.list or {}) / ROWS))
    if pages > 1 then self:drawself() end
  end
  return ui
end

local function remoteDraw(menu, mx, my, bg)
  if bg then return end
  local grey = { 170, 160, 140, 1 }
  tn.draw.text('Shard', mx + SHARD_SLOT[1] + 10 - math.floor(textW('Shard') / 2), my + SHARD_SLOT[2] + 20, grey)
  tn.draw.text('Frog', mx + FROG_SLOT[1] + 10 - math.floor(textW('Frog') / 2), my + FROG_SLOT[2] + 20, grey)
  local list = S.list or {}
  if #list == 0 then
    tn.draw.text('No Helilypads yet', mx + LIST_X + 4, my + LIST_Y + 1, grey)
  end
  local pages = math.max(1, math.ceil(#list / ROWS))
  if pages > 1 then
    local t = tostring(S.page) .. ' / ' .. tostring(pages)
    tn.draw.text(t, mx + LIST_X + math.floor((ROW_W - textW(t)) / 2), my + PAGE_Y, grey)
  end
end

-- gamepad: move to the nearest thing in that direction, so right from the
-- shard or frog still finds a row when the list is short
local function patchNav()
  if S.nav_patched or game.ui == nil or game.ui.findUI == nil then return end
  local orig = game.ui.findUI
  game.ui.findUI = function(menu, direction, additional)
    local cur = game.g.highlighted_ui
    local cmenu = cur and cur.getMenu and cur:getMenu()
    if not (cmenu and cmenu.inst and cmenu.inst.oid == REMOTE and isActive()) then
      return orig(menu, direction, additional)
    end
    local function centre(u)
      return u.x + u.bbox.l + u.bbox.w / 2, u.y + u.bbox.t + u.bbox.h / 2
    end
    local cx, cy = centre(cur)
    local best, best_score = nil, nil
    for _, u in ipairs(cmenu.ui) do
      if u ~= cur and u.visible and u.bbox and (u.tt_usable == nil or u.tt_usable()) then
        local ux, uy = centre(u)
        local along, across
        if direction == 'down' then along, across = uy - cy, math.abs(ux - cx)
        elseif direction == 'up' then along, across = cy - uy, math.abs(ux - cx)
        elseif direction == 'right' then along, across = ux - cx, math.abs(uy - cy)
        else along, across = cx - ux, math.abs(uy - cy) end
        if along > 0 then
          local score = along + across * 2
          if best_score == nil or score < best_score then best, best_score = u, score end
        end
      end
    end
    if best then return best end
    return orig(menu, direction, additional) -- off the edge: to your bag etc.
  end
  S.nav_patched = true
end

local function buildRemote()
  if S.ui and not S.ui.destroyed then return S.ui end
  local p = game.g.player
  local obj = game.class.mobj:new(p.x, p.y, game.g.dictionary[REMOTE], p.layer)
  obj.persistent = true
  obj.visible = false
  obj.disabled = true
  obj.sprite_id = 'sp_none'
  obj.scripts.save = nil -- the window is never saved
  obj.menu.label = 'HELILYPAD REMOTE'
  obj.menu.scripts.draw = remoteDraw
  for i = 1, ROWS do makeRow(obj.menu, i) end
  makePageButton(obj.menu, LIST_X, 'sp_button_icon_previous', -1)
  makePageButton(obj.menu, LIST_X + ROW_W - 9, 'sp_button_icon_next', 1)
  local orig_close = obj.menu.scripts.close
  obj.menu.scripts.close = function(m, ...)
    returnItems(m)
    return orig_close(m, ...)
  end
  S.ui = obj
  return obj
end

-- put a Mirror Shard in for you, if you carry one: in your bag first, then
-- in any backpack you carry
local function autofillShard(menu)
  local slot = menu.slots[1]
  if slot.props.item ~= '' then return end
  local function take(slots)
    for _, s in ipairs(slots) do
      if s.props.item == SHARD and (s.props.count or 0) > 0 then
        s:call('decr', 1)
        slot:call('set', SHARD, 1, {})
        return true
      end
    end
    return false
  end
  local mine = playerSlots()
  if take(mine) then return end
  for _, s in ipairs(mine) do
    local bindex = s.props.item:find('backpack') == 1 and s.props.stats and s.props.stats.bindex
    if bindex then
      for _, g in ipairs(game.g.gobjects or {}) do
        if g.props and g.props.bindex == bindex and g.menu and g.menu.slots then
          if take(g.menu.slots) then return end
        end
      end
    end
  end
end

local function openRemote()
  local obj = buildRemote()
  local menu = obj.menu
  if menu.is_open then menu:close(); return end
  S.list = allPads()
  S.page = 1
  menu.mscale_x, menu.mscale_y = 1, 1
  menu.x = game.g.camera.x + (game.g.game_width - menu.w) / 2
  menu.y = game.g.camera.y + (game.g.game_height - menu.h) / 2
  if game.g.steamdeck then menu.x = math.floor(game.g.camera.x + 124 + 15) end
  if game.g.steamdeck then tn.util.closeMenus() end
  obj.x, obj.y, obj.layer = game.g.player.x, game.g.player.y, game.g.player.layer
  menu:open()
  -- skip the grow-in animation: it's run by the window's own object, which
  -- stops updating once you've moved far away, leaving a thin sliver
  menu.mscale_x, menu.mscale_y = 0, 0
  autofillShard(menu)
  if game.g.gamepad == true then
    if game.g.steamdeck then
      if not game.g.player.minimenu.is_open then game.g.player:call('openInventory') end
    else
      game.g.player:call('openInventory')
    end
    game.g.highlighted_menu = menu
    game.g.highlighted_ui = menu.slots[2]
  end
end

local function patchBindex()
  if game.ui == nil or game.ui.openBindex == nil or game.ui.heli_bindex then return end
  local orig = game.ui.openBindex
  game.ui.openBindex = function(slot, ...)
    if slot and slot.props and slot.props.item == REMOTE then
      if isActive() and game.g.game_state == 'GAME' then
        local ok, err = pcall(openRemote)
        if not ok then print('[Helilypads] ' .. tostring(err)) end
      end
      return
    end
    return orig(slot, ...)
  end
  game.ui.heli_bindex = true
end

-- Remotes handed out before the fix have a count of 1: set them to 0
local function fixRemoteCounts(slots)
  for _, s in ipairs(slots) do
    if s.props and s.props.item == REMOTE and s.props.count ~= 0 then s.props.count = 0 end
  end
end

local function fixAllRemotes()
  fixRemoteCounts(playerSlots())
  if game.g.hand then fixRemoteCounts({ game.g.hand }) end
  for _, g in ipairs(game.g.gobjects or {}) do
    if g.menu and g.menu.slots then fixRemoteCounts(g.menu.slots) end
  end
end

-------------------------------------------------------------------------------
-- hooks
-------------------------------------------------------------------------------

local function drawToast()
  local t = S.toast
  if t == nil then return end
  local w = math.min(textW(t.text) + 16, game.g.game_width - 20)
  local x = math.floor((game.g.game_width - w) / 2)
  local y = 8
  tn.draw.slice('sp_tooltip', 1, x, y, w - 4, 12)
  tn.draw.text(t.text, x + 6, y + 1, { 255, 255, 255, 1 })
end

return {

  load = function(mod_id)
    S.mod_id = mod_id
    S.chest, S.bp_taken, S.renaming, S.toast = nil, false, nil, nil
    makePadClass()
    define()
    pcall(buildSprites)
    patchBindex()
    pcall(patchNav)
    pcall(restoreDisguised)
    return true
  end,

  start = function()
    pcall(restoreDisguised)
    S.chest, S.bp_taken = nil, false
  end,

  step = function(dt)
    S.skip_click = false
    if not tn.internals.sprites['sp_' .. PAD] then pcall(buildSprites) end
    if S.toast then
      S.toast.t = S.toast.t - dt
      if S.toast.t <= 0 then S.toast = nil end
    end
    if game.g.game_state ~= 'GAME' or not isActive() then return end
    local ok, err = pcall(stepRename)
    if not ok then print('[Helilypads] ' .. tostring(err)) end
    ok, err = pcall(stepBlueprint)
    if not ok then print('[Helilypads] ' .. tostring(err)) end
    pcall(fixRemoteCounts, playerSlots())
    if game.g.hand then pcall(fixRemoteCounts, { game.g.hand }) end
    if S.ui and S.ui.menu.is_open then S.list = allPads() end
  end,

  tock = function()
    pcall(fixAllRemotes)
    patchShop()
    patchNpc()
    patchBindex()
    pcall(patchNav)
  end,

  -- Steam Deck: A on the name box starts renaming before the game handles
  -- the press, so the game opens its on-screen keyboard for it
  gamepad = function(gtype, button)
    if gtype ~= 'pressed' or button ~= 'a' or not isActive() then return end
    local ui = game.g.highlighted_ui
    local menu = game.g.highlighted_menu
    if ui == nil or menu == nil or menu.tt_namebox ~= ui then return end
    local pad = menu.inst
    if S.renaming then pad = S.renaming.pad end
    if S.renaming and S.renaming.pad.menu == menu then
      endRename()
    else
      startRename(pad)
    end
    S.skip_click = true
  end,

  -- keyboard: Enter finishes, Escape cancels
  key = function(k)
    if S.renaming == nil then return end
    if k == 'escape' then
      S.renaming.proxy.props.text = S.renaming.pad.props.tt_name or ''
      endRename()
    end
  end,

  draw = function(dtype)
    if dtype == 'ui' then pcall(drawToast) end
  end,

}
