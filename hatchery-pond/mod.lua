-- Hatchery Pond
-- A nursery and a feeder in one bigger machine, placed in water.
--  * Frogspawn + magic mud + water bucket work exactly like the nursery.
--  * When the tadpoles are ready they go to the feed slot, then into the
--    feeding tank when it's free. A bucket of tadpoles can also be dropped
--    into the feed slot to skip the mud.
--  * 7 insect slots, one per flavour, feed the tadpoles until they grow
--    into frogs, which hop out into the water like they do from a feeder.
-- Crafted at the carpenter (extra row at the bottom of their shop, or the
-- Machines tab with Mudcow Core) from
-- 1 Nursery + 1 Feeder + 5 Waterproof.
--
-- WARNING: pick up all Hatchery Ponds with a hammer before switching this
-- mod off, or the game won't know what they are when it loads your save.

local OID = 'hatcherypond'
local TASTES = { 'salty', 'sweet', 'sour', 'bitter', 'umami', 'spicy', 'slimy' }
local NARROW = 14                -- the nursery tank is this much thinner than the nursery's
local W, H = 170, 133           -- menu size
local OUT_X = 98 - NARROW       -- nursery output slot (top) and feed slot (under it)
local FEED_X, FEED_Y = OUT_X, 50
local FTX, FTY = OUT_X + 36, 22 -- feeding tank position in the menu
local BUG_X, BUG_Y = 6, 106     -- first insect slot
local BUG_GAP = 23
local FEED = 6 + #TASTES        -- slot index of the feed slot (after the insect slots)
local LAST_BUG = 5 + #TASTES
local TANK_W, WATER_W = 44, 36  -- narrower than the feeder's tank (114 / 106)
local NUR_W = 43 - NARROW       -- nursery tank frame (game: 43)
local NUR_IN = 35 - NARROW      -- nursery water + mud layers (game: 35)
local NBAR_W = 31 - NARROW      -- nursery progress bar (game: 31)
local ARROW_W = 70 - NARROW     -- long arrow from the frogspawn slot (game: 70)

game.hatchery_pond = game.hatchery_pond or {}
local S = game.hatchery_pond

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

-------------------------------------------------------------------------------
-- sprites: built at runtime from the game's own nursery + feeder art
-------------------------------------------------------------------------------

local function buildSprites()
  if tn.internals.sprites['sp_' .. OID] then return true end
  local nur = tn.internals.sprites['sp_nursery']
  local fed = tn.internals.sprites['sp_feeder']
  local nuri = tn.internals.sprites['sp_nursery_item']
  local fedi = tn.internals.sprites['sp_feeder_item']
  if not (nur and fed and nuri and fedi) then return false end

  local canvas = love.graphics.newCanvas(96, 32)
  canvas:setFilter('nearest', 'nearest')
  love.graphics.push('all')
  love.graphics.setCanvas(canvas)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setShader()
  love.graphics.setColor(1, 1, 1, 1)
  -- world sprite, 3 frames (land / water / mud) of 32x16: one long tub.
  -- The nursery tub is stretched sideways by repeating its 2px plank pattern,
  -- then teal stripes (feeder colours) over the planks on the lower right.
  -- Stripes from the right: up, then downs with gaps of 1, 1, 1, 2, 2, 3 px.
  local function rgb(r, g, b) love.graphics.setColor(r / 255, g / 255, b / 255, 1) end
  local STRIPES = { 28, 26, 24, 22, 19, 16, 12 }
  local DOWN = { { 'E', 'D', 'D' }, { 'D', 'D', 'E' }, { 'D', 'D', 'D' } }
  local COL = { L = { 110, 214, 196 }, C = { 38, 130, 140 }, B = { 150, 120, 129 }, D = { 35, 158, 154 }, E = { 31, 184, 168 }, F = { 94, 75, 94 }, G = { 125, 96, 110 } }
  local function px(name, x, y)
    rgb(COL[name][1], COL[name][2], COL[name][3])
    love.graphics.rectangle('fill', x, y, 1, 1)
  end
  -- a few ripples and glints so the stretched water isn't one repeating pattern
  local WATER = {
    { 9, 3, 'L' }, { 10, 3, 'L' }, { 14, 3, 'C' }, { 15, 3, 'D' }, { 19, 3, 'L' },
    { 7, 4, 'D' }, { 8, 4, 'E' }, { 12, 4, 'D' }, { 13, 4, 'E' }, { 17, 4, 'C' }, { 18, 4, 'C' },
    { 21, 4, 'E' }, { 22, 4, 'L' }, { 23, 4, 'E' },
    { 10, 5, 'D' }, { 11, 5, 'D' }, { 15, 5, 'L' }, { 16, 5, 'L' }, { 20, 5, 'D' },
    { 13, 2, 'D' }, { 14, 2, 'D' }, { 22, 2, 'D' },
  }
  local function stripes(ox)
    for _, w in ipairs(WATER) do px(w[3], ox + w[1], w[2]) end
    -- behind them: the same planks as the left side (pale line on row 8,
    -- light/dark columns on the other rows)
    local left = STRIPES[#STRIPES] - 1
    for x = left, 28 do
      for _, y in ipairs({ 7, 9, 10 }) do px(x % 2 == 1 and 'G' or 'F', ox + x, y) end
      px('B', ox + x, 8)
    end
    for i, x in ipairs(STRIPES) do
      if i == 1 then -- 'up' stripe
        px('D', ox + x, 7); px('E', ox + x, 8); px('D', ox + x, 9); px('G', ox + x, 10)
      else
        local c = DOWN[(i - 2) % 3 + 1]
        px(c[1], ox + x, 8); px(c[2], ox + x, 9); px(c[3], ox + x, 10)
      end
    end
    love.graphics.setColor(1, 1, 1, 1)
  end
  for f = 1, 3 do
    local ox = (f - 1) * 32
    local q = nur.frames[math.min(f, #nur.frames)]
    local nx, ny = q:getViewport()
    local left = love.graphics.newQuad(nx, ny, 8, 16, nur.texture)
    local mid = love.graphics.newQuad(nx + 6, ny, 2, 16, nur.texture)
    local right = love.graphics.newQuad(nx + 8, ny, 8, 16, nur.texture)
    love.graphics.draw(nur.texture, left, ox, 0)
    for m = 0, 7 do
      love.graphics.draw(nur.texture, mid, ox + 8 + m * 2, 0)
    end
    love.graphics.draw(nur.texture, right, ox + 24, 0)
    stripes(ox)
  end
  -- item icon, 2 frames of 16x16: left half nursery, right half feeder
  for f = 1, 2 do
    local ox = (f - 1) * 16
    local nq = nuri.frames[math.min(f, #nuri.frames)]
    local fq = fedi.frames[math.min(f, #fedi.frames)]
    local nx, ny = nq:getViewport()
    local fx, fy = fq:getViewport()
    local left = love.graphics.newQuad(nx, ny, 8, 16, nuri.texture)
    local right = love.graphics.newQuad(fx + 8, fy, 8, 16, fedi.texture)
    love.graphics.draw(nuri.texture, left, ox, 16)
    love.graphics.draw(fedi.texture, right, ox + 8, 16)
  end
  love.graphics.pop()

  tn.internals.textures['hatcherypond_tex'] = { id = 'hatcherypond_tex', image = canvas }
  tn.class.sprite:new('sp_' .. OID, 'hatcherypond_tex', 0, 0, 32, 16, 3)
  tn.class.sprite:new('sp_' .. OID .. '_item', 'hatcherypond_tex', 0, 16, 16, 16, 2)
  return true
end

-- narrower copies of the game's nursery + feeder art, made by cutting the
-- middle out (left half + right half)
local CUTS = {
  { 'sp_gui_tank3', 'sp_tt_tank3', TANK_W },
  { 'sp_gui_tank3_water', 'sp_tt_tank3_water', WATER_W },
  { 'sp_gui_tank2', 'sp_tt_tank2', NUR_W },
  { 'sp_gui_tank2_water', 'sp_tt_tank2_water', NUR_IN },
  { 'sp_gui_nursery_sand1', 'sp_tt_sand1', NUR_IN },
  { 'sp_gui_nursery_sand2', 'sp_tt_sand2', NUR_IN },
  { 'sp_gui_nursery_bar', 'sp_tt_nbar', NBAR_W },
  { 'sp_ui_arrow3w', 'sp_tt_arrow3w', ARROW_W },
}

local function buildTank()
  if tn.internals.sprites['sp_tt_arrow3w'] then return true end
  local cw, ch = 0, 0
  for _, c in ipairs(CUTS) do
    local spr = tn.internals.sprites[c[1]]
    if not (spr and spr.frames and spr.frames[1]) then return false end
    cw = math.max(cw, c[3] * #spr.frames)
    local _, _, _, h = spr.frames[1]:getViewport()
    ch = ch + h
  end
  local canvas = love.graphics.newCanvas(cw, ch)
  canvas:setFilter('nearest', 'nearest')
  love.graphics.push('all')
  love.graphics.setCanvas(canvas)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setShader()
  love.graphics.setColor(1, 1, 1, 1)
  local y, made = 0, {}
  for _, c in ipairs(CUTS) do
    local spr, w_new = tn.internals.sprites[c[1]], c[3]
    local _, _, w_old, h = spr.frames[1]:getViewport()
    local left = math.ceil(w_new / 2)
    local right = w_new - left
    for f = 1, #spr.frames do
      local qx, qy = spr.frames[f]:getViewport()
      local ox = (f - 1) * w_new
      love.graphics.draw(spr.texture, love.graphics.newQuad(qx, qy, left, h, spr.texture), ox, y)
      love.graphics.draw(spr.texture, love.graphics.newQuad(qx + w_old - right, qy, right, h, spr.texture), ox + left, y)
    end
    made[#made + 1] = { c[2], y, w_new, h, #spr.frames }
    y = y + h
  end
  love.graphics.pop()
  tn.internals.textures['hatcherypond_tank'] = { id = 'hatcherypond_tank', image = canvas }
  for _, m in ipairs(made) do
    tn.class.sprite:new(m[1], 'hatcherypond_tank', 0, m[2], m[3], m[4], m[5])
  end
  return true
end

-------------------------------------------------------------------------------
-- dictionary + text
-------------------------------------------------------------------------------

-- flavours the tadpoles in the feeding tank eat (nil when the tank is empty)
local function eatenTastes(inst)
  if inst == nil or inst.props.stats == nil then return nil end
  local def = game.g.dictionary[inst.props.stats.species]
  if def == nil or type(def.taste) ~= 'table' then return nil end
  local set = {}
  for t = 1, #def.taste do set[def.taste[t]] = true end
  return set
end

-- flavour icon: while tadpoles are in the tank, the flavours they eat get a
-- green frame (yellow, blinking, if there are no insects of that flavour) and
-- the other flavours are dimmed
local function drawFlavour(ui, sx, sy, menu)
  local set = eatenTastes(menu.inst)
  local f = ui.props.flavour
  local sf = ui.sprite_frame or 1
  if tn.highlighted.ui == ui.id or ui.selected then sf = sf + 1 end
  if set == nil then
    tn.draw.sprite(ui.sprite_id, sf, sx, sy)
    return
  end
  if not set[f] then
    tn.draw.sprite(ui.sprite_id, sf, sx, sy, 0, 1, 1, 0, 0, 0.3)
    return
  end
  local have = false
  local slots = menu.slots
  for s = 6, LAST_BUG do
    local it = slots[s].props.item
    if it ~= '' and slots[s].props.count > 0 and game.g.dictionary[it] and game.g.dictionary[it].taste == f then
      have = true
    end
  end
  local col = { 110, 220, 90 }
  if not have then
    if math.floor(love.timer.getTime() * 2) % 2 == 1 then col = nil else col = { 250, 210, 70 } end
  end
  if col then
    love.graphics.setColor(col[1] / 255, col[2] / 255, col[3] / 255, 1)
    love.graphics.rectangle('fill', sx, sy - 1, 12, 1)
    love.graphics.rectangle('fill', sx, sy + 12, 12, 1)
    love.graphics.rectangle('fill', sx - 1, sy, 1, 12)
    love.graphics.rectangle('fill', sx + 12, sy, 1, 12)
    love.graphics.setColor(1, 1, 1, 1)
  end
  tn.draw.sprite(ui.sprite_id, sf, sx, sy)
end

local function crittersWithTaste(taste)
  local list = {}
  for oid, def in pairs(game.g.dictionary) do
    if type(oid) == 'string' and type(def) == 'table' and oid:find('^critter%d+$') and def.taste == taste then
      table.insert(list, oid)
    end
  end
  table.sort(list)
  return list
end

local function addToMachines(oid)
  local def = game.g.dictionary[oid]
  if def == nil then return end
  def.machines = def.machines or {}
  for m = 1, #def.machines do
    if def.machines[m] == OID then return end
  end
  table.insert(def.machines, OID)
end

local function defineMachine()
  local slots = {
    { 6, 16, 1, { 'frogspawn' }, 5 }, -- 1 frogspawn
    { OUT_X, 16, 2, nil, 3 },         -- 2 nursery output (tadpoles move on to the feed slot)
    { 6, 39, 1, { 'magicmud' }, 3 },  -- 3 magic mud
    { 6, 62, 1, { 'bucket2' }, 3 },   -- 4 water buckets
    { FTX, FTY + 46, 2 },             -- 5 empty buckets out (under the feeding tank)
  }
  for t = 1, #TASTES do
    local allowed = crittersWithTaste(TASTES[t])
    table.insert(slots, { BUG_X + (t - 1) * BUG_GAP, BUG_Y, 1, allowed })
    for a = 1, #allowed do addToMachines(allowed[a]) end
  end
  -- 13 feed slot: tadpoles here go into the feeding tank. The nursery's go
  -- through it, and you can drop a bucket of tadpoles in to skip the mud.
  table.insert(slots, { FEED_X, FEED_Y, 1, { 'tadpoles' }, 3 })
  addToMachines('frogspawn')
  addToMachines('magicmud')
  addToMachines('tadpoles')

  game.g.dictionary[OID] = {
    oid = OID,
    category = 'frogs',
    tools = { 'mouse', 'hammer' },
    hp = { 2, 2 },
    depth = -2,
    placeable = OID,
    ground = { 'water' },
    dynamic = true,
    menu = {
      w = W, h = H, type = 'sp_menu4',
      slots = slots,
      help = {
        { 6, 16, 20, 20, 3, 'green' },
        { 6, 39, 20, 43, 2, 'blue' },
        { 41, 16, NUR_W - 2, 66, 4, 'orange' },
        { OUT_X, 16, 20, 20, 5, 'red' },
        { FEED_X, FEED_Y, 20, 20, 3, 'green' },
        { FTX + 1, FTY + 1, TANK_W - 1, 43, 4, 'orange' },
        { FTX, FTY + 46, 20, 20, 5, 'red' },
        { BUG_X, BUG_Y - 12, (#TASTES * BUG_GAP) - 3, 32, 2, 'blue' },
      }
    },
    antifreeze = true,
    recipe = { 1, { 'nursery', 1 }, { 'feeder', 1 }, { 'waterproof', 5 } },
  }

  local L = game.g.locale
  L[OID .. '_name'] = 'Hatchery Pond'
  L[OID .. '_tooltip'] = 'Hatches frogspawn with magic mud, then feeds the tadpoles until they grow into frogs.'
  L[OID .. '_help1'] = 'Frogspawn Input'
  L[OID .. '_help2'] = 'Magic Mud + Water Input'
  L[OID .. '_help3'] = 'Nursery Tank'
  L[OID .. '_help4'] = 'Tadpoles (move to the feeding tank)'
  L[OID .. '_help5'] = 'Feeding Tank'
  L[OID .. '_help6'] = 'Empty Bucket Output'
  L[OID .. '_help7'] = 'Bug Input (one slot per flavour)'
end

-------------------------------------------------------------------------------
-- the machine
-------------------------------------------------------------------------------

-------------------------------------------------------------------------------
-- saving: the game loads a save BEFORE it loads mods, so a machine it doesn't
-- know would crash it. So our machines are saved looking like a Multicrate
-- (with the real type noted in data.tt_real) and turned back into themselves
-- as soon as this mod has loaded. The Multicrate version holds a copy of the
-- items, so if the mod is ever switched off you get a Multicrate with your
-- things in it (up to its 60 slots) instead of losing them.
-------------------------------------------------------------------------------

local BASE_SLOTS = 60 -- the Multicrate's slots

local function disguiseSave(obj, base, fillSlots)
  if obj == nil or obj.tt_disguised or obj.scripts.save == nil then return end
  local orig = obj.scripts.save
  obj.scripts.save = function(o, ...)
    local d = orig(o, ...)
    if type(d) == 'table' then
      d.data = d.data or {}
      d.data.tt_real = o.oid
      d.data.tt_layout = 2 -- feed slot at 13 (older saves had the tank's copy there)
      d.oid = base
      if fillSlots then
        local ok, slots = pcall(fillSlots, o, d.slots or {})
        if ok and type(slots) == 'table' then d.slots = slots end
      end
    end
    return d
  end
  obj.tt_disguised = true
end

local function restoreDisguised(oids, keepSlots)
  local file = game.g.settings and game.g['file_' .. tostring(game.g.settings.file)]
  if type(file) ~= 'table' or type(file.objs) ~= 'table' then return end
  for _, saved in ipairs(file.objs) do
    local real = type(saved.data) == 'table' and saved.data.tt_real or nil
    if real and oids[real] and game.class[real] and game.g.dictionary[real] then
      for _, o in pairs(tn.internals.objs) do
        if o.oid == saved.oid and not o.destroyed and o.x == saved.x and o.y == saved.y
        and o.layer == saved.layer and o.class == 'MENUOBJ' then
          if o.menu and o.menu.is_open then o.menu:close() end
          o:destroy()
          local copy = {}
          for k, v in pairs(saved) do copy[k] = v end
          copy.oid = real
          if not keepSlots then copy.slots = nil end -- items come from the mod's own data
          -- saved before the feed slot existed: slot 13 was a copy of the
          -- feeding tank's tadpoles (only there for the Multicrate), drop it
          if real == OID and type(copy.slots) == 'table' and saved.data.tt_layout ~= 2 then
            local old = {}
            for s = 1, math.min(#copy.slots, FEED - 1) do old[s] = copy.slots[s] end
            copy.slots = old
          end
          local inst = game.class[real]:new(saved.x, saved.y, game.g.dictionary[real], saved.layer)
          inst:call('load', copy)
          -- the game hid other-world things before we got here: do the same
          if inst.props.dream_only then
            inst.visible = game.g.world == 'dream'
            inst.disabled = game.g.world ~= 'dream'
          elseif inst.props.awake_only then
            inst.visible = game.g.world == 'awake'
            inst.disabled = game.g.world ~= 'awake'
          end
          break
        end
      end
    end
  end
end

game.class[OID] = {

  new = function(self, x, y, def, layer)
    local obj = game.class.mobj:new(x, y, def, layer)
    obj:extend(self)
    obj:define({
      working = false,
      error = tn.class.text:new(),
      error_type = 0,
      error_ui = nil,
      -- nursery part
      n_working = false,
      n_tadpoles = {},
      p_start = 0,
      p_end = 60,
      -- feeder part
      stats = nil,
      tadpoles = {},
      f_ok = false,
      f_start = 0,
      f_end = 10,
      species = '',
      variant = '',
      busy = false,
    })
    obj.skeys = { 'p_start', 'f_start', 'stats', 'species', 'variant' }
    local menu = obj.menu
    menu.label = 'HATCHERY POND' -- menu header (the game uses the internal name)
    -- nursery tank, arrows and mud layer icons (same spots as the nursery)
    local narrow = buildTank()
    menu.tank = game.class.ui_nursery_tank:new(40, 15, menu)
    if narrow then
      menu.tank.sprite_id = 'sp_tt_tank2'
      menu.tank.width = NUR_W - 1
    end
    game.class.ui_progress:new(27, 21, narrow and 'sp_tt_arrow3w' or 'sp_ui_arrow3w', menu, 'nursery1', OID .. '_help3')
    game.class.ui_progress:new(27, 44, 'sp_ui_arrow1w', menu, 'nursery2')
    game.class.ui_progress:new(27, 67, 'sp_ui_arrow1w', menu, 'nursery3')
    menu.layer1 = game.class.ui_buff:new(40 + NUR_W, 44, menu)
    menu.layer2 = game.class.ui_buff:new(40 + NUR_W, 57, menu)
    menu.layer3 = game.class.ui_buff:new(40 + NUR_W, 70, menu)
    -- feeding tank
    menu.props.ftank = tn.class.ui:new(FTX, FTY, narrow and 'sp_tt_tank3' or 'sp_gui_tank3', menu, 'tank')
    menu.props.ftank:extend(game.class.ui_feeder_tank) -- its tooltip
    -- flavour icons above each insect slot
    for t = 1, #TASTES do
      local ic = game.class.ui_flicon:new(BUG_X + (t - 1) * BUG_GAP + 4, BUG_Y - 13, menu, TASTES[t])
      ic.scripts = ic.scripts or {}
      ic.scripts.draw = function(u, x, y) drawFlavour(u, x, y, menu) end
    end
    menu.scripts.draw = self.mdraw
    disguiseSave(obj, 'crate3', function(o, slots)
      -- the pond's own slots come first (they load back into the same places),
      -- then any tadpoles still in the feeding tank as a tadpoles item
      local out = {}
      for s = 1, #slots do out[s] = slots[s] end
      if o.props.stats ~= nil and #out < BASE_SLOTS then
        out[#out + 1] = { item = 'tadpoles', count = 0, stats = tn.util.copy(o.props.stats) }
      end
      return out
    end)
    return obj
  end,

  destroy = function(self)
    -- hammered: drop any tadpoles still in the feeding tank (like the feeder does)
    local p = game.g.player
    if self.props.stats ~= nil and game.g.game_state == 'GAME' and p and game.g.highlighted_obj == self then
      local equipped = p:call('equipped').props.item
      if equipped:find('hammer') == 1 then
        local item = game.class.item:new(self.x, self.y, 'tadpoles', 0, tn.util.copy(self.props.stats))
        item.in_bounds = true
        self.props.stats = nil
      end
    end
    for t = 1, #self.props.n_tadpoles do self.props.n_tadpoles[t]:destroy() end
    for t = 1, #self.props.tadpoles do self.props.tadpoles[t]:destroy() end
    self.props.n_tadpoles = {}
    self.props.tadpoles = {}
    game.class.obj.destroy(self)
  end,

  -- nursery half: same rules as the game's nursery
  nurseryChange = function(self)
    local slots = self.menu.slots
    local spawn, output, mud, water = slots[1], slots[2], slots[3], slots[4]
    if water.props.item ~= '' and water.props.count >= 1 and output.props.item == '' then
      output:call('set', 'bucket2', 1, {})
      output.props.timeout = true
      output:alarm(2, 1)
      water:call('decr')
    end
    local m = self.menu
    if mud.props.item == 'magicmud' then
      m.layer3.props.mushroom = mud.props.stats.mushroom1
      m.layer3.props.hybrid = mud.props.stats.mushroom1_hybrid or ''
      m.layer2.props.mushroom = mud.props.stats.mushroom2
      m.layer2.props.hybrid = mud.props.stats.mushroom2_hybrid or ''
      m.layer1.props.mushroom = mud.props.stats.mushroom3
      m.layer1.props.hybrid = mud.props.stats.mushroom3_hybrid or ''
    else
      m.layer1.props.mushroom = ''
      m.layer2.props.mushroom = ''
      m.layer3.props.mushroom = ''
    end
    if spawn.props.item == 'frogspawn' and mud.props.item == 'magicmud' and output.props.item == 'bucket2' then
      if not self.props.n_working then
        self.props.n_working = true
        self.props.p_start = 0
        for t = 1, 5 do
          local tp = game.class.tadpole:new(love.math.random(5, 4 + NUR_IN - 5), love.math.random(40, 60), 'frogspawn1', nil)
          tp.props.type = 2
          table.insert(self.props.n_tadpoles, tp)
        end
        if self:alarmv(100) == 0 then self:alarm(100, 0.1) end
      end
      return nil
    end
    -- not running: work out what's missing
    local err = nil
    local have_something = spawn.props.item ~= '' or mud.props.item ~= '' or output.props.item ~= ''
    if have_something and output.props.item ~= 'tadpoles' then
      if spawn.props.item ~= 'frogspawn' then
        err = { game.g.locale['nursery_error1'], spawn }
      elseif mud.props.item ~= 'magicmud' then
        err = { game.g.locale['nursery_error2'], mud }
      elseif output.props.item ~= 'bucket2' then
        err = { game.g.locale['nursery_error3'], water }
      end
    end
    for t = 1, #self.props.n_tadpoles do self.props.n_tadpoles[t]:destroy() end
    self.props.n_tadpoles = {}
    self.props.n_working = false
    self.props.p_start = 0
    self:alarm(100, 0)
    return err
  end,

  -- tadpoles ready + feeding tank empty: move them across
  transfer = function(self)
    local slots = self.menu.slots
    local output, feed = slots[2], slots[FEED]
    local moved = false
    for _ = 1, 2 do
      -- feed slot -> feeding tank (when it's empty); the bucket comes back out
      if feed.props.item == 'tadpoles' and self.props.stats == nil then
        self.props.stats = tn.util.copy(feed.props.stats)
        self.props.f_start = 0
        local buckets = slots[5]
        if buckets.props.item == '' then
          buckets:call('set', 'bucket1', 1, {})
        else
          buckets:call('incr', 1)
        end
        feed:call('clear')
        game.g.audio:call('play', 'splish')
        moved = true
      end
      -- nursery output -> feed slot (when it's free)
      if output.props.item == 'tadpoles' and feed.props.item == '' then
        feed:call('set', 'tadpoles', 0, tn.util.copy(output.props.stats))
        output:call('clear')
        moved = true
      end
    end
    return moved
  end,

  -- feeder half: same rules as the game's feeder, with 7 insect slots
  feederChange = function(self)
    if self.props.stats == nil then
      self.props.f_ok = false
      return nil
    end
    if #self.props.tadpoles == 0 then
      for b = 1, 3 do
        local tp = game.class.tadpole:new(3 + (b - 1) * 11, 15, 'tadpole1', b + 1)
        table.insert(self.props.tadpoles, tp)
      end
      local potential = game.genetics.calculateSpecies(self.props.stats)
      self.props.species = self.props.stats.species
      self.props.variant = 'a'
      if #potential > 0 then
        self.props.species = potential[1].oid
        self.props.variant = potential[1].variant
      end
    end
    local def = game.g.dictionary[self.props.stats.species]
    if def == nil then return nil end
    local missing = nil
    for t = 1, #def.taste do
      local found = false
      for s = 6, LAST_BUG do
        local slot = self.menu.slots[s]
        if slot.props.item ~= '' and slot.props.count > 0 and game.g.dictionary[slot.props.item]
          and game.g.dictionary[slot.props.item].taste == def.taste[t] then
          found = true
        end
      end
      if not found and missing == nil then missing = def.taste[t] end
    end
    if missing then
      self.props.f_ok = false
      local str = game.g.locale['label_taste_' .. missing] or missing
      return { (game.g.locale['feeder_error1']:gsub('{{FLAVOUR}}', str)), nil }
    end
    self.props.f_ok = true
    if self:alarmv(101) == 0 then self:alarm(101, 0.1) end
    return nil
  end,

  change = function(self, slot)
    if self.props.busy then return end
    self.props.busy = true
    local ok, err = pcall(function()
      local nerr = self:call('nurseryChange')
      if self:call('transfer') then
        nerr = self:call('nurseryChange')
      end
      local ferr = self:call('feederChange')
      game.ui.setError(self)
      -- like the feeder, a missing flavour always shows; nursery hints only while open
      local shown = ferr
      if shown == nil and self.menu.is_open then shown = nerr end
      if shown then
        game.ui.setError(self, shown[1], 1, shown[2])
      end
    end)
    self.props.busy = false
    if not ok then error(err, 0) end
  end,

  -- nursery progress (same timings as the nursery)
  alarm100 = function(self)
    if game.g.game_state == 'GAME' and not game.g.paused then
      local progamount = tn.util.ternary(game.g.player.props.sitting, 1, 0.1)
      self.props.p_start = self.props.p_start + progamount
    end
    local tps = self.props.n_tadpoles
    for i, at in ipairs({ 8, 16, 24 }) do
      if math.floor(self.props.p_start) == at and tps[i] and tps[i].props.type ~= 3 then
        tps[i]:call('move', love.math.random(8, 4 + NUR_IN - 11), love.math.random(15, 35), 3, 'sp_tadpole1')
      end
    end
    if self.props.p_start >= self.props.p_end then
      local m = self.menu
      local stats = tn.util.copy(m.slots[1].props.stats)
      local changes = game.genetics.calculateChange(
        m.layer1.props.mushroom, m.layer2.props.mushroom, m.layer3.props.mushroom,
        m.layer1.props.hybrid, m.layer2.props.hybrid, m.layer3.props.hybrid
      )
      if changes.trait_a ~= 0 and changes.trait_n ~= 0 and changes.trait_o ~= 0
        and changes.trait_u ~= 0 and changes.trait_r ~= 0 and changes.trait_e ~= 0
        and changes.trait_s ~= 0 then
        game.progress.unlockAchievement(73)
      end
      for t = 1, #game.g.traits do
        local tr = game.g.traits[t]
        stats[tr] = tn.util.clamp(stats[tr] + changes['trait_' .. tr], 1, 7)
      end
      for t = 1, #tps do tps[t]:destroy() end
      self.props.n_tadpoles = {}
      self.props.p_start = 0
      m.slots[1]:call('clear')
      m.slots[2]:call('set', 'tadpoles', 0, stats)
    else
      if self.visible and love.math.random(100) < 20 then
        game.g.psystem_aobj:create('bubbles', self.x + love.math.random(0, 10), self.y)
      end
      self:alarm(100, 0.1)
    end
  end,

  -- feeding loop (same timings and rules as the feeder)
  alarm101 = function(self)
    if self.props.f_ok and game.g.game_state == 'GAME' and not game.g.paused then
      local progamount = tn.util.ternary(game.g.player.props.sitting, 1, 0.1)
      self.props.f_start = self.props.f_start + progamount
    end
    if self.props.stats == nil then
      self:alarm(101, 0)
      return nil
    end
    if self.props.f_start < self.props.f_end then
      self:alarm(101, 0.1)
      return nil
    end
    self.props.f_start = 0
    local still_going = 0
    local taste = game.g.dictionary[self.props.stats.species].taste
    for t = 1, #self.props.tadpoles do
      local tp = self.props.tadpoles[t]
      if not tp.props.finished then
        local inputs = {}
        for s = 6, LAST_BUG do
          local slot = self.menu.slots[s]
          if slot.props.item ~= '' and slot.props.count > 0 then
            for ta = 1, #taste do
              if game.g.dictionary[slot.props.item].taste == taste[ta] then
                table.insert(inputs, slot)
                break
              end
            end
          end
        end
        if tp.props.delay > 0 then
          tp.props.delay = tp.props.delay - 1
        elseif tp.props.hp < tp.props.max_hp then
          local chosen = inputs[love.math.random(1, math.max(1, #inputs))]
          if chosen ~= nil then
            local amount_add = 1
            local spawn_max = game.g.dictionary[chosen.props.item].spawn_max
            if spawn_max and spawn_max == 5 then amount_add = 3 end
            if spawn_max and spawn_max == 10 then amount_add = 2 end
            tp.props.hp = tp.props.hp + amount_add
            if love.math.random(100) > 50 then chosen:call('decr') end
          end
        end
        if tp.props.hp >= tp.props.max_hp then
          tp.props.finished = true
          self:call('hatchFrog')
        else
          still_going = still_going + 1
        end
      end
    end
    if still_going > 0 then
      self:alarm(101, 0.1)
    else
      for t = 1, #self.props.tadpoles do self.props.tadpoles[t]:destroy() end
      self.props.tadpoles = {}
      self.props.stats = nil
      self.props.species = ''
      self.props.variant = ''
      self.props.f_ok = false
      self:alarm(101, 0)
      -- pull in the next batch of tadpoles if one is waiting
      self:call('change')
    end
  end,

  -- a grown frog hops out into the water (copied from the feeder)
  hatchFrog = function(self)
    local stats = self.props.stats
    local tpx = math.floor(self.x + 16)
    local tpy = math.floor(self.y + 8)
    local frog = game.class.frog:new(tpx, tpy, self.props.species, 0)
    frog.props.traits.gen = stats.gen
    local prog = game.g.progress.frogs[self.props.species]
    if prog then
      if prog.generation == nil then prog.generation = 1 end
      if frog.props.traits.gen and frog.props.traits.gen > prog.generation then
        prog.generation = frog.props.traits.gen
      end
    end
    frog.props.dream_only = self.props.dream_only
    frog.props.awake_only = self.props.awake_only
    if (frog.props.dream_only and game.g.world ~= 'dream') or (frog.props.awake_only and game.g.world ~= 'awake') then
      frog.visible = false
      frog.disabled = true
    end
    if stats.ancestors then
      for a = 1, 6 do
        if stats.ancestors[a] ~= 0 then
          frog.props.traits.ancestors[a] = tn.util.copy(stats.ancestors[a])
        end
      end
    end
    local fvariant = self.props.variant
    if self.props.species == 'frog29' then
      if game.g.world == 'awake' then fvariant = 'a' end
      if game.g.world == 'dream' and not self.disabled then fvariant = 'b' end
      local ancestor = stats.ancestors and stats.ancestors[6]
      if ancestor and ancestor ~= 0 and ancestor.a == 7 and ancestor.n == 7 and ancestor.o == 7
        and ancestor.u == 7 and ancestor.r == 7 and ancestor.e == 7 and ancestor.s == 7 then
        fvariant = 'c'
      end
    end
    frog.props.traits.variant = fvariant
    for r = 1, #game.g.traits do
      local trait = game.g.traits[r]
      frog.props.traits[trait] = stats[trait]
    end
    -- keep a breeding goal (from the "What was this frog for?!" mod) if there is one
    if type(stats.goal) == 'table' then frog.props.traits.goal = tn.util.copy(stats.goal) end
    local roll = love.math.random(1, 2)
    local xr = tn.util.ternary(roll == 1, love.math.random(tpx - 24, tpx - 16), love.math.random(tpx + 16, tpx + 24))
    local yr = tn.util.ternary(roll == 1, love.math.random(tpy - 16, tpy - 8), love.math.random(tpy + 8, tpy + 16))
    frog:call('hop', xr, yr)
    game.progress.checkAction('new', 'frog')
  end,

  mdraw = function(menu, mx, my, bg)
    local inst = menu.inst
    local slots = menu.slots
    if bg == true then
      -- nursery progress bars (as in the nursery)
      tn.draw.sprite('sp_gui_progress_bg', 2, mx + 27, my + 21, 0, ARROW_W, 10)
      local prog = (inst.props.p_start / inst.props.p_end) * ARROW_W
      tn.draw.sprite('sp_gui_progress_bg', 1, mx + 27, my + 21, 0, prog, 10)
      tn.draw.sprite('sp_gui_progress_bg', tn.util.ternary(slots[3].props.item == 'magicmud', 1, 2), mx + 27, my + 44, 0, 13, 10)
      tn.draw.sprite('sp_gui_progress_bg', tn.util.ternary(slots[4].props.item == 'bucket2', 1, 2), mx + 27, my + 67, 0, 13, 10)
      -- arrows: nursery output -> down to the feed slot -> right to the feeding tank
      local ax, ay = mx + OUT_X + 5, my + 37
      tn.draw.sprite('sp_gui_progress_bg', tn.util.ternary(slots[2].props.item == 'tadpoles', 1, 2), ax, ay, 0, 10, 13)
      tn.draw.sprite('sp_ui_arrow1w', 1, ax + 10, ay, math.pi / 2)
      tn.draw.sprite('sp_gui_progress_bg', tn.util.ternary(inst.props.stats ~= nil, 1, 2), mx + FEED_X + 21, my + FEED_Y + 5, 0, 13, 10)
      tn.draw.sprite('sp_ui_arrow1w', 1, mx + FEED_X + 21, my + FEED_Y + 5)
      -- feeding tank water
      if inst.props.stats ~= nil and tn.internals.sprites['sp_tt_tank3_water'] then
        tn.draw.sprite('sp_tt_tank3_water', 1, mx + FTX + 4, my + FTY + 4)
      else
        tn.draw.sprite('sp_gui_progress_bg', 2, mx + FTX + 4, my + FTY + 4, 0, WATER_W, 35)
      end
    else
      -- nursery water + magic mud layers
      if slots[4].props.item == 'bucket2' or slots[2].props.item == 'bucket2' then
        tn.draw.sprite(tn.internals.sprites['sp_tt_tank2_water'] and 'sp_tt_tank2_water' or 'sp_gui_tank2_water', 1, mx + 44, my + 19)
      end
      if slots[3].props.item == 'magicmud' then
        local s1 = tn.internals.sprites['sp_tt_sand1'] and 'sp_tt_sand1' or 'sp_gui_nursery_sand1'
        local s2 = tn.internals.sprites['sp_tt_sand2'] and 'sp_tt_sand2' or 'sp_gui_nursery_sand2'
        local layers = { { menu.layer1, 25, s2 }, { menu.layer2, 38, s2 }, { menu.layer3, 51, s1 } }
        for l = 1, 3 do
          local layer, oy, spr = layers[l][1], layers[l][2], layers[l][3]
          if layer.props.mushroom ~= '' and game.g.colors[layer.props.mushroom] then
            tn.draw.color(game.g.colors[layer.props.mushroom][2])
            tn.draw.sprite(spr, 1, mx + 44, my + 15 + oy)
            if layer.props.hybrid ~= '' and game.g.colors[layer.props.hybrid] then
              tn.draw.color(game.g.colors[layer.props.hybrid][3])
              tn.draw.sprite(spr, 2, mx + 44, my + 15 + oy)
            end
            tn.draw.color()
          end
        end
      end
      if slots[4].props.item == 'bucket2' then
        local prog = (inst.props.p_start / inst.props.p_end) * NBAR_W
        tn.draw.sprite('sp_gui_progress_bg', 1, mx + 46, my + 21, 0, prog, 4)
        tn.draw.sprite(tn.internals.sprites['sp_tt_nbar'] and 'sp_tt_nbar' or 'sp_gui_nursery_bar', 1, mx + 46, my + 21)
      end
      for t = 1, #inst.props.n_tadpoles do
        local tp = inst.props.n_tadpoles[t]
        -- keep them inside the thinner tank (water runs from 4 to 4 + NUR_IN)
        local tx = tn.util.clamp(tp.x, 4, 4 + NUR_IN - 7)
        tn.draw.sprite(tp.sprite_id, tp.sprite_frame, mx + 40 + tx + tn.util.ternary(tp.props.type == 3, tp.scale_ox, 0), my + 15 + tp.y, 0, tp.scale_x, 1)
      end
      -- feeding tank tadpoles with their growth bars
      for t = 1, #inst.props.tadpoles do
        local tp = inst.props.tadpoles[t]
        if not tp.props.finished then
          local tpx = math.floor(mx + FTX + 4 + tn.util.clamp(tp.x, 0, WATER_W - 7))
          local tpy = math.floor(my + FTY + 4 + tp.y)
          tn.draw.sprite('sp_tadpole1', tp.sprite_frame, tpx + tp.scale_ox, tpy, 0, tp.scale_x, 1)
          tn.draw.sprite('sp_gui_feeder_hp', 2, tpx, tpy - 2, 0, (tp.props.hp / tp.props.max_hp) * 7, 1)
        end
      end
    end
  end,

}

-------------------------------------------------------------------------------
-- carpenter shop: add an extra row with the Hatchery Pond
-------------------------------------------------------------------------------

-- shared with Storage Crates: extra rows in the carpenter's shop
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


-- Mudcow Core (optional): it rebuilds the vendors' shops with tabs, so with it
-- on our items go in through its shop API instead of an extra row
local function mudcowOn()
  for _, m in ipairs(game.g.mods or {}) do
    if m.title == 'Mudcow Core' and m.active == true then return true end
  end
  return false
end

local function mudcowAdd(reg_id, fn)
  game.g.mudcow = game.g.mudcow or {}
  game.g.mudcow.shops = game.g.mudcow.shops or {}
  if game.g.mudcow.shops[reg_id] == nil then game.g.mudcow.shops[reg_id] = fn end
end

local function patchShop()
  if mudcowOn() then
    mudcowAdd('tintans_hatchery_pond', function(api)
      api.add('hopert', 'machine', { item = OID, craft = { { 'nursery', 1 }, { 'feeder', 1 }, { 'waterproof', 5 } } })
    end)
    return
  end
  pcall(shopAdd, OID)
end

-------------------------------------------------------------------------------
-- placement: both tiles under the pond must be open water
-------------------------------------------------------------------------------

-- same ground rules the game uses for the feeder (incl. water inside buildings)
local function rightHalfOk(target_x, target_y)
  local x2 = target_x + 16
  local ground = game.collision.getTile(x2, target_y, -1)
  local raw_ground = ground
  local floor_id = game.collision.getFloor(x2, target_y)
  local water_id = game.g.tilesets.water:getval(tn.util.gridpos(x2), tn.util.gridpos(target_y))
  local ice = game.g.tilesets.ice:getval(tn.util.gridpos(x2), tn.util.gridpos(target_y)) > 1
  if ground == 'water' and floor_id ~= '' and floor_id ~= nil then ground = 'floor' end
  if ground == 'water' and ice then ground = 'floor' end
  if water_id == 42 or water_id == 43 then ground = 'inside' end
  if raw_ground == 'indoor_water' and ground == 'inside' then ground = 'water' end
  return ground == 'water'
end

local function beforeClick(btn)
  if btn ~= 1 or game.g.game_state ~= 'GAME' then return end
  local p = game.g.player
  local equipped = p:call('equipped')
  if equipped == nil or equipped.props.item ~= OID then return end
  local mouse_x = math.floor(game.g.mouse.x + game.g.camera.draw_x)
  local mouse_y = math.floor(game.g.mouse.y + game.g.camera.draw_y)
  if not rightHalfOk(mouse_x - 8, mouse_y - 8) then
    -- make the game's own placement check fail for this click
    S.saved_ground = game.g.dictionary[OID].ground
    game.g.dictionary[OID].ground = { 'nowhere' }
  end
end

local function afterClick()
  if S.saved_ground then
    game.g.dictionary[OID].ground = S.saved_ground
    S.saved_ground = nil
  end
end

-------------------------------------------------------------------------------

return {

  load = function(mod_id)
    S.mod_id = mod_id
    defineMachine()
    buildSprites()
    patchShop()
    pcall(restoreDisguised, { [OID] = true }, true)
    return true
  end,

  start = function()
    pcall(restoreDisguised, { [OID] = true }, true)
  end,

  step = function(dt)
    if not S.sprites_ok then S.sprites_ok = buildSprites() end
    afterClick() -- safety: always put the placement rule back
  end,

  tock = function()
    patchShop()
  end,

  mouse = function(mtype, btn, phase)
    if mtype ~= 'pressed' then return end
    if phase == 'before' then beforeClick(btn) else afterClick() end
  end,

}
