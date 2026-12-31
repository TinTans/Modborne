-- Storage Crates
-- Three crates that each hold an unlimited amount of one kind of thing:
--  * Spore Crate    - spores            (Spore Net + Multicrate)
--  * Mud Crate      - magic mud         (Bucket of Mud + Multicrate)
--  * Mushroom Crate - mushrooms/hybrids (Cultivator + Multicrate)
-- All are made at the carpenter. Each has a filter bar (trait A N O U R E S and
-- effect + - x, the Mud Crate just + -) like the Alchemist Filter; hybrids and muds are judged by their
-- combined effect.
--
-- How it works: everything is kept in a list on the crate (saved with the
-- crate). The 18 slots you see are a window onto that list (one page at a
-- time). Taking from or putting into those slots updates the list, so all the
-- normal slot controls work (drag, shift-click, gamepad). Stacks over 999 show
-- their full amount; you take up to 999 at a time.

local TRAITS = { 'a', 'n', 'o', 'u', 'r', 'e', 's' }
local MODES = { '+', '-', 'x' }
local COLS, ROWS = 6, 3
local PER_PAGE = COLS * ROWS
local INPUT = PER_PAGE + 1 -- the put-things-in slot comes last: the game treats
                           -- a crate's slot 1 as its 'preview' slot
local SLOT_STEP = 23
local GRID_X, GRID_Y = 6, 32
local BAR_Y = 16
local BTN = 12
local BOTTOM_Y = GRID_Y + ROWS * SLOT_STEP + 2
local W = GRID_X * 2 + COLS * SLOT_STEP - 3
local H = BOTTOM_Y + 26
local MAX = 999

local CRATES = {
  {
    oid = 'tcrate_sp', name = 'Spore Crate', icon = 'sp_spore1_item',
    -- label: three green spores
    art = { '....oo..', '...oYYo.', '...oYyo.', '.oo..oo.', 'oYYo.oo.', 'oYyooYYo', '.oo.oYyo', '.....oo.' },
    tooltip = 'A crate that can hold any number of spores. Filter them by what their mushroom does.',
    allowed = { 'sporex' }, kind = 'spore',
    recipe = { 1, { 'net2', 1 }, { 'crate3', 1 }, { '', 0 } },
  },
  {
    oid = 'tcrate_mud', name = 'Mud Crate', icon = 'sp_bucket3_item',
    -- label: an 8x8 Bucket of Mud in the game's bucket colours
    art = { '..aaaa..', '.abbbba.', 'abeccdba', 'abcedcba', 'afbbbbga', 'agfgfgfa', '.agfgfa.', '..aaaa..' },
    tooltip = 'A crate that can hold any number of magic muds. Filter them by their combined effect.',
    allowed = { 'magicmud' }, kind = 'mud',
    recipe = { 1, { 'bucket3', 1 }, { 'crate3', 1 }, { '', 0 } },
  },
  {
    oid = 'tcrate_shroom', name = 'Mushroom Crate', icon = 'sp_mushroom1_item',
    -- label: a red toadstool
    art = { '..aaaa..', '.aRWRRa.', 'aRRRRWRa', 'arrrrrra', '.aawwaa.', '..aWwa..', '..aWwa..', '..aaaa..' },
    tooltip = 'A crate that can hold any number of mushrooms, hybrids too. Filter them by what they do.',
    allowed = { 'mushroomx' }, kind = 'mushroom',
    recipe = { 1, { 'cultivator', 1 }, { 'crate3', 1 }, { '', 0 } },
  },
}
-- (the names must not contain 'spore', 'mushroom' or 'powder': the game treats
-- anything named like that as a real spore/mushroom/powder)
local BY_OID = {}
for _, c in ipairs(CRATES) do BY_OID[c.oid] = c end

game.storage_crates = game.storage_crates or {}
local S = game.storage_crates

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

local function singular(item)
  local def = game.g.dictionary[item]
  return def ~= nil and def.singular == true
end

local function accepts(crate, item)
  if item == nil or item == '' then return false end
  if crate.kind == 'spore' then return item:match('^spore%d+$') ~= nil end
  if crate.kind == 'mud' then return item == 'magicmud' end
  return item:match('^mushroom%d+$') ~= nil or item:match('^hmushroom%d+_mushroom%d+$') ~= nil
end

-------------------------------------------------------------------------------
-- effects (same maths as the game: +/- first, then multipliers, then
-- MAX/MIN, then suppress)
-------------------------------------------------------------------------------

local function netEffects(oids)
  local sum, mult, final, seen = {}, {}, {}, {}
  for _, oid in ipairs(oids) do
    local def = game.g.dictionary[oid]
    if def ~= nil and def.buff_col ~= nil and def.buff_mod ~= nil then
      for b = 1, #def.buff_col do
        local t, m = def.buff_col[b], def.buff_mod[b]
        seen[t] = true
        sum[t] = sum[t] or 0
        if m == '➕1' then sum[t] = sum[t] + 1
        elseif m == '➖1' then sum[t] = sum[t] - 1
        elseif m == '*2' then mult[t] = (mult[t] or 1) * 2
        elseif m == '*-1' then mult[t] = (mult[t] or 1) * -1
        elseif m == 'MAX' or m == 'MIN' then
          if final[t] ~= 'SUPRESS' then final[t] = m end
        elseif m == 'SUPRESS' then final[t] = 'SUPRESS'
        end
      end
    end
  end
  local out = {}
  for t in pairs(seen) do
    local v = sum[t] * (mult[t] or 1)
    if final[t] == 'SUPRESS' then out[t] = 'x'
    elseif final[t] == 'MAX' then out[t] = '+'
    elseif final[t] == 'MIN' then out[t] = '-'
    elseif v > 0 then out[t] = '+'
    elseif v < 0 then out[t] = '-'
    elseif mult[t] ~= nil then out[t] = 'x'
    end
  end
  return out
end

local function mushroomsOf(entry)
  local item = entry.item
  local list = {}
  local function add(m)
    if type(m) == 'string' and m ~= '' then
      m = m:gsub('hmushroom', 'mushroom')
      table.insert(list, m)
    end
  end
  if item:match('^spore%d+$') then
    add(item:gsub('spore', 'mushroom'))
  elseif item:match('^hmushroom') then
    local a, b = item:match('^hmushroom(%d+)_mushroom(%d+)$')
    add('mushroom' .. tostring(a)); add('mushroom' .. tostring(b))
  elseif item:match('^mushroom%d+$') then
    add(item)
  elseif item == 'magicmud' and type(entry.stats) == 'table' then
    for l = 1, 3 do
      add(entry.stats['mushroom' .. l])
      add(entry.stats['mushroom' .. l .. '_hybrid'])
    end
  end
  return list
end

-- x also matches any trait with a multiplier or other special effect
-- (x2, x-1, suppress), whatever the total comes to (e.g. +1 and x2)
local function hasSpecial(oids, trait)
  for _, oid in ipairs(oids) do
    local def = game.g.dictionary[oid]
    if def ~= nil and def.buff_col ~= nil and def.buff_mod ~= nil then
      for b = 1, #def.buff_col do
        local m = def.buff_mod[b]
        if (m == '*2' or m == '*-1' or m == 'SUPRESS')
        and (trait == nil or def.buff_col[b] == ('trait_' .. trait)) then
          return true
        end
      end
    end
  end
  return false
end

-- muds: only real changes count. A suppressed trait (or a multiplier with
-- nothing to multiply) leaves that trait unchanged, so it never matches
local function entryMatches(entry, f, kind)
  if f.trait == nil and f.mode == nil then return true end
  local oids = mushroomsOf(entry)
  if kind ~= 'mud' and f.mode == 'x' and hasSpecial(oids, f.trait) then return true end
  local net = netEffects(oids)
  for t, m in pairs(net) do
    if (kind ~= 'mud' or m ~= 'x') and (f.trait == nil or t == ('trait_' .. f.trait)) and (f.mode == nil or m == f.mode) then
      return true
    end
  end
  return false
end

local function sortKey(entry)
  local item = entry.item
  local n = tonumber(item:match('^spore(%d+)$') or item:match('^mushroom(%d+)$') or '')
  if n then return n * 100 end
  local a, b = item:match('^hmushroom(%d+)_mushroom(%d+)$')
  if a then return tonumber(a) * 100 + tonumber(b) end
  return 0
end

-------------------------------------------------------------------------------
-- sprites: the Multicrate with a small label of what it holds
-------------------------------------------------------------------------------

local function buildSprites()
  if tn.internals.sprites['sp_sc_btn'] then return true end
  local cr = tn.internals.sprites['sp_crate3']
  local cri = tn.internals.sprites['sp_crate3_item']
  if not (cr and cri) then return false end
  for _, c in ipairs(CRATES) do
    if tn.internals.sprites[c.icon] == nil then return false end
  end
  local n = #CRATES
  local canvas = love.graphics.newCanvas(48 + 32 + BTN * 4, 32 * n)
  canvas:setFilter('nearest', 'nearest')
  love.graphics.push('all')
  love.graphics.setCanvas(canvas)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setShader()
  local function label(ox, oy)
    love.graphics.setColor(0.13, 0.11, 0.10, 1)
    love.graphics.rectangle('fill', ox + 3, oy + 3, 10, 10)
    love.graphics.setColor(0.86, 0.80, 0.66, 1)
    love.graphics.rectangle('fill', ox + 4, oy + 4, 8, 8)
    love.graphics.setColor(1, 1, 1, 1)
  end
  local ART_COL = { a = { 31, 38, 37 }, b = { 150, 120, 129 }, c = { 59, 47, 67 }, d = { 86, 68, 87 },
    e = { 69, 56, 77 }, f = { 94, 75, 94 }, g = { 125, 96, 110 },
    R = { 189, 98, 98 }, r = { 150, 70, 88 }, W = { 233, 230, 226 }, w = { 207, 204, 202 },
    Y = { 160, 222, 110 }, y = { 96, 172, 82 }, o = { 40, 92, 60 } }
  local function picture(c, ox, oy)
    if c.art then
      for y, row in ipairs(c.art) do
        for x = 1, #row do
          local col = ART_COL[row:sub(x, x)]
          if col then
            love.graphics.setColor(col[1] / 255, col[2] / 255, col[3] / 255, 1)
            love.graphics.rectangle('fill', ox + 3 + x, oy + 3 + y, 1, 1)
          end
        end
      end
      love.graphics.setColor(1, 1, 1, 1)
    else
      local ic = tn.internals.sprites[c.icon]
      love.graphics.draw(ic.texture, ic.frames[1], ox + 4, oy + 4, 0, 0.5, 0.5)
    end
  end
  for i, c in ipairs(CRATES) do
    local oy = (i - 1) * 32
    -- world sprite: 3 frames of 16x16
    for f = 1, 3 do
      local ox = (f - 1) * 16
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(cr.texture, cr.frames[math.min(f, #cr.frames)], ox, oy)
      label(ox, oy)
      picture(c, ox, oy)
    end
    -- item icon: 2 frames of 16x16, label only on the first
    for f = 1, 2 do
      local ox = 48 + (f - 1) * 16
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(cri.texture, cri.frames[math.min(f, #cri.frames)], ox, oy)
      if f == 1 then
        label(ox, oy)
        picture(c, ox, oy)
      end
    end
  end
  -- filter button: 4 frames 12x12 (normal / hover / on / on + hover)
  local fills = { { 0.20, 0.16, 0.13 }, { 0.30, 0.24, 0.19 }, { 0.85, 0.72, 0.38 }, { 0.95, 0.84, 0.50 } }
  for f = 1, 4 do
    local ox = 80 + (f - 1) * BTN
    love.graphics.setColor(0.10, 0.08, 0.06, 1)
    love.graphics.rectangle('fill', ox + 1, 0, BTN - 2, BTN)
    love.graphics.rectangle('fill', ox, 1, BTN, BTN - 2)
    love.graphics.setColor(fills[f][1], fills[f][2], fills[f][3], 1)
    love.graphics.rectangle('fill', ox + 1, 1, BTN - 2, BTN - 2)
  end
  love.graphics.pop()
  tn.internals.textures['storagecrates_tex'] = { id = 'storagecrates_tex', image = canvas }
  for i, c in ipairs(CRATES) do
    local oy = (i - 1) * 32
    tn.class.sprite:new('sp_' .. c.oid, 'storagecrates_tex', 0, oy, 16, 16, 3)
    tn.class.sprite:new('sp_' .. c.oid .. '_item', 'storagecrates_tex', 48, oy, 16, 16, 2)
  end
  tn.class.sprite:new('sp_sc_btn', 'storagecrates_tex', 80, 0, BTN, BTN, 4)
  return true
end

-------------------------------------------------------------------------------
-- dictionary, text, shop
-------------------------------------------------------------------------------

local function addMachine(item, oid)
  local def = game.g.dictionary[item]
  if type(def) ~= 'table' then return end
  def.machines = def.machines or {}
  for _, m in ipairs(def.machines) do if m == oid then return end end
  table.insert(def.machines, oid)
end

local function defineCrates()
  local L = game.g.locale
  for _, c in ipairs(CRATES) do
    local slots = {}
    for r = 0, ROWS - 1 do
      for col = 0, COLS - 1 do
        table.insert(slots, { GRID_X + col * SLOT_STEP, GRID_Y + r * SLOT_STEP, 3, c.allowed })
      end
    end
    table.insert(slots, { 6, BOTTOM_Y, 1, c.allowed }) -- INPUT: put things in here
    game.g.dictionary[c.oid] = {
      oid = c.oid,
      category = 'storage',
      tools = { 'mouse', 'hammer' },
      hp = { 2, 2 },
      depth = -2,
      placeable = c.oid,
      frogspot = { { 3, -5 } },
      ground = { 'grass', 'floor', 'inside', 'water', 'mud' },
      dynamic = true,
      menu = {
        w = W, h = H, type = 'sp_menu3',
        slots = slots,
        help = {
          { 6, BOTTOM_Y, 20, 20, 2, 'blue' },
          { GRID_X, GRID_Y, COLS * SLOT_STEP - 3, ROWS * SLOT_STEP - 3, 3, 'green' },
          { 6, BAR_Y, W - 12, BTN, 4, 'orange' },
        }
      },
      antifreeze = true,
      recipe = c.recipe,
    }
    L[c.oid .. '_name'] = c.name
    L[c.oid .. '_tooltip'] = c.tooltip
    L[c.oid .. '_help1'] = 'Put things in here (or any slot)'
    L[c.oid .. '_help2'] = 'Storage: unlimited, one page at a time'
    L[c.oid .. '_help3'] = 'Filter by trait and effect'
    for n = 1, 24 do
      if c.kind == 'spore' then addMachine('spore' .. n, c.oid) end
      if c.kind == 'mushroom' then addMachine('mushroom' .. n, c.oid) end
    end
    if c.kind == 'mushroom' then addMachine('hmushroom', c.oid) end
    if c.kind == 'mud' then addMachine('magicmud', c.oid) end
  end
end

-- shared with Hatchery Pond: extra rows in the carpenter's shop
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
    mudcowAdd('tintans_storage_crates', function(api)
      for _, c in ipairs(CRATES) do
        local craft = {}
        for i = 2, #c.recipe do
          if c.recipe[i][1] ~= '' then craft[#craft + 1] = { c.recipe[i][1], c.recipe[i][2] } end
        end
        api.add('hopert', 'furniture', { item = c.oid, craft = craft })
      end
    end)
    return
  end
  for _, c in ipairs(CRATES) do pcall(shopAdd, c.oid) end
end

-------------------------------------------------------------------------------
-- the crate
-------------------------------------------------------------------------------

local function textW(label)
  local ok, w = pcall(function() return tn.internals.font_char_active:getWidth(label) - 1 end)
  if ok then return w end
  return #label * 5
end

local function shortCount(n)
  if n < 10000 then return tostring(n) end
  if n < 1000000 then return tostring(math.floor(n / 1000)) .. 'k' end
  return tostring(math.floor(n / 1000000)) .. 'm'
end

local Crate = {}

-- the entries shown with the current filter, in order
function Crate.visible(self)
  local list = {}
  for i, e in ipairs(self.props.store) do
    if entryMatches(e, self.props.filter, BY_OID[self.oid].kind) then
      e._i = i
      table.insert(list, e)
    end
  end
  table.sort(list, function(a, b)
    local ka, kb = sortKey(a), sortKey(b)
    if ka ~= kb then return ka < kb end
    return a._i < b._i
  end)
  return list
end

local function setSlot(slot, item, count, stats)
  slot.props.item = item
  slot.props.count = count
  slot.props.stats = stats or {}
end

-- show the current page in the view slots (no change events)
function Crate.refresh(self)
  local list = Crate.visible(self)
  local pages = math.max(1, math.ceil(#list / PER_PAGE))
  if self.props.page > pages then self.props.page = pages end
  if self.props.page < 1 then self.props.page = 1 end
  self.props.pages = pages
  self.props.shown_total = #list
  local start = (self.props.page - 1) * PER_PAGE
  self.props.binds = {}
  setSlot(self.menu.slots[INPUT], '', 0, {})
  for i = 1, PER_PAGE do
    local slot = self.menu.slots[i]
    local e = list[start + i]
    if e then
      local shown = singular(e.item) and 0 or math.min(e.count, MAX)
      setSlot(slot, e.item, shown, tn.util.copy(e.stats or {}))
      self.props.binds[i] = { entry = e, shown = shown, item = e.item }
    else
      setSlot(slot, '', 0, {})
    end
  end
  self.props.synced = true
end

local function findEntry(self, item)
  for i, e in ipairs(self.props.store) do
    if e.item == item then return i, e end
  end
end

local function removeEntry(self, entry)
  for i, e in ipairs(self.props.store) do
    if e == entry then table.remove(self.props.store, i) return end
  end
end

function Crate.absorb(self, item, count, stats)
  local crate = BY_OID[self.oid]
  if not accepts(crate, item) then return false end
  if singular(item) then
    table.insert(self.props.store, { item = item, count = 1, stats = tn.util.copy(stats or {}) })
  else
    if count <= 0 then return true end
    local _, e = findEntry(self, item)
    if e then e.count = e.count + count
    else table.insert(self.props.store, { item = item, count = count, stats = {} }) end
  end
  return true
end

-- a slot changed: work out what was taken / added and update the list
function Crate.change(self, slot)
  if self.props.busy or not self.props.synced or slot == nil then return end
  self.props.busy = true
  local ok, err = pcall(function()
    local idx = slot.props.index
    if idx == nil then
      for s = 1, #self.menu.slots do if self.menu.slots[s] == slot then idx = s end end
    end
    local b = self.props.binds[idx]
    local item, count = slot.props.item, slot.props.count
    if b and item == b.item and not singular(item) then
      b.entry.count = b.entry.count + (count - b.shown)
      b.shown = count
      if b.entry.count <= 0 then removeEntry(self, b.entry) end
    else
      if b then
        if singular(b.item) then
          removeEntry(self, b.entry)
        else
          b.entry.count = b.entry.count - b.shown
          if b.entry.count <= 0 then removeEntry(self, b.entry) end
        end
        self.props.binds[idx] = nil
      end
      if item ~= '' then
        if not Crate.absorb(self, item, count, slot.props.stats) then
          -- shouldn't happen (the slot only accepts the right things); drop it out
          local it = game.class.item:new(self.x, self.y, item, count, tn.util.copy(slot.props.stats or {}))
          it.in_bounds = true
        end
      end
    end
    Crate.refresh(self)
  end)
  self.props.busy = false
  if not ok then print('[storage-crates] ' .. tostring(err)) end
end

-- hammered: the game drops what's in the visible slots; drop the rest here
function Crate.destroy(self)
  local p = game.g.player
  if game.g.game_state == 'GAME' and p and game.g.highlighted_obj == self and self.props.store then
    local eq = p:call('equipped')
    if eq and eq.props.item:find('hammer') == 1 then
      local shown = {}
      for _, b in pairs(self.props.binds or {}) do shown[b.entry] = (shown[b.entry] or 0) + (singular(b.item) and 1 or b.shown) end
      for _, e in ipairs(self.props.store) do
        local left = e.count - (shown[e] or 0)
        while left > 0 do
          local n = singular(e.item) and 1 or math.min(left, MAX)
          local it = game.class.item:new(self.x, self.y, e.item, singular(e.item) and 0 or n, tn.util.copy(e.stats or {}))
          it.in_bounds = true
          left = left - n
        end
      end
      self.props.store = {}
    end
  end
  game.class.obj.destroy(self)
end

local function filterOn(self)
  local f = self.props.filter
  return f.trait ~= nil or f.mode ~= nil
end

local function makeFilterButton(obj, x, kind, value)
  local ui = tn.class.ui:new(x, BAR_Y, 'sp_sc_btn', obj.menu, 'sc_filter')
  ui.scripts.click = function(self)
    local f = obj.props.filter
    if kind == 'trait' then
      if f.trait == value then f.trait = nil else f.trait = value end
    else
      if f.mode == value then f.mode = nil else f.mode = value end
    end
    obj.props.page = 1
    game.g.audio:call('play', 'click')
    Crate.refresh(obj)
  end
  ui.scripts.draw = function(self)
    local f = obj.props.filter
    local on = (kind == 'trait' and f.trait == value) or (kind == 'mode' and f.mode == value)
    self.sprite_frame = on and 3 or 1
    local sx, sy = self:drawself()
    local label, color, top, h
    if kind == 'trait' then
      local name = game.g.locale['label_trait_' .. value] or value
      label = string.upper(name:sub(1, 1))
      color = game.g.colors['trait_' .. value]
      top, h = 3, 7
    else
      label = value
      color = { 255, 255, 255, 1 }
      if value == '+' then top, h = 6, 3 elseif value == '-' then top, h = 7, 1 else top, h = 5, 5 end
    end
    if on then color = { 40, 25, 12, 1 } end
    tn.draw.text(label, sx + math.floor((BTN - textW(label)) / 2), sy + math.floor((BTN - h) / 2) - top, color)
  end
  ui.scripts.tooltip = function(self)
    if kind == 'trait' then
      return { title = 'Filter by trait', desc = game.g.locale['label_trait_' .. value] or value }
    end
    local names = { ['+'] = 'Increases', ['-'] = 'Decreases', x = 'Multiplies or other' }
    return { title = 'Filter by effect', desc = names[value] }
  end
  return ui
end

local function makePageButton(obj, x, spr, dir)
  local ui = game.class.ui_button:new(x, BOTTOM_Y + 3, spr, obj.menu, 'sc_page')
  ui.scripts.click = function(self)
    local pages = obj.props.pages or 1
    obj.props.page = ((obj.props.page - 1 + dir) % pages) + 1
    game.g.audio:call('play', 'click')
    Crate.refresh(obj)
  end
  return ui
end

local function mdraw(menu, mx, my, bg)
  local obj = menu.inst
  if bg ~= true or obj == nil then return end
  local text = 'Page ' .. tostring(obj.props.page) .. '/' .. tostring(obj.props.pages or 1)
  local cx = 6 + 20 + 3 + 13 + 2
  local cw = W - cx - 13 - 8
  tn.draw.text(text, mx + cx, my + BOTTOM_Y + 2, { 255, 255, 255, 1 }, nil, cw, 'center')
  local n = #obj.props.store
  local sub = tostring(n) .. (n == 1 and ' kind' or ' kinds')
  if obj.oid == 'tcrate_mud' then sub = tostring(n) .. (n == 1 and ' mud' or ' muds') end
  if filterOn(obj) then sub = tostring(obj.props.shown_total or 0) .. ' of ' .. sub end
  tn.draw.text(sub, mx + cx, my + BOTTOM_Y + 11, { 170, 160, 140, 1 }, nil, cw, 'center')
end

-- show real totals over 999 on top of the slot's own number
local function wrapSlotDraw(obj, slot)
  local orig = slot.scripts.draw
  slot.scripts.draw = function(self, sx, sy, ...)
    local r1 = orig and orig(self, sx, sy, ...)
    local b = obj.props.binds and obj.props.binds[self.props.index]
    if b and self.visible and b.entry.count > b.shown and not singular(b.item) then
      local px, py = math.floor(self.x - tn.internals.view.draw_x), math.floor(self.y - tn.internals.view.draw_y)
      tn.draw.color(30, 24, 20, 1)
      love.graphics.rectangle('fill', px + 1, py + 13, 18, 7)
      tn.draw.color()
      tn.draw.text(shortCount(b.entry.count), px - 2, py + 14, { 255, 230, 140, 1 }, game.g.font_num, 22, 'right')
    end
    return r1
  end
end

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

local function makeClass(c)
  game.class[c.oid] = {
    new = function(self, x, y, def, layer)
      local obj = game.class.mobj:new(x, y, def, layer)
      obj:extend(self)
      obj:define({ store = {}, page = 1, pages = 1, binds = {}, synced = false, busy = false, filter = {} })
      obj.menu.label = string.upper(c.name) -- menu header (the game uses the internal name)
      obj.skeys = { 'store' }
      for i, t in ipairs(TRAITS) do makeFilterButton(obj, 6 + (i - 1) * 13, 'trait', t) end
      -- a mud's final effects are only ups and downs, so the Mud Crate has no x
      local modes = c.kind == 'mud' and { '+', '-' } or MODES
      for i, m in ipairs(modes) do makeFilterButton(obj, 6 + 7 * 13 + 4 + (i - 1) * 13, 'mode', m) end
      makePageButton(obj, 6 + 20 + 3, 'sp_button_icon_previous', -1)
      makePageButton(obj, W - 13 - 6, 'sp_button_icon_next', 1)
      obj.menu.scripts.draw = mdraw
      for s = 1, PER_PAGE do pcall(wrapSlotDraw, obj, obj.menu.slots[s]) end
      -- the slots are only a view: save them empty (everything is in 'store')
      local orig_save = obj.scripts.save
      obj.scripts.save = function(o, ...)
        local data = orig_save(o, ...)
        if data and data.slots then
          for s = 1, #data.slots do data.slots[s] = { item = '', count = 0, stats = {} } end
        end
        return data
      end
      disguiseSave(obj, 'crate3', function(o)
        -- a copy of what's stored, as normal stacks (up to the Multicrate's 60 slots)
        local out = {}
        for _, e in ipairs(o.props.store or {}) do
          local left = e.count
          while left > 0 and #out < BASE_SLOTS do
            if singular(e.item) then
              out[#out + 1] = { item = e.item, count = 0, stats = tn.util.copy(e.stats or {}) }
              left = 0
            else
              local n = math.min(left, MAX)
              out[#out + 1] = { item = e.item, count = n, stats = {} }
              left = left - n
            end
          end
        end
        for s = #out + 1, BASE_SLOTS do out[s] = { item = '', count = 0, stats = {} } end
        return out
      end)
      obj.props.synced = true
      return obj
    end,
    change = Crate.change,
    destroy = Crate.destroy,
  }
end

-- the game's "sort" would shuffle the view slots: our crates sort themselves
local function patchSort()
  if game.ui == nil or game.ui.sortMenu == nil or game.ui.sc_sort then return end
  local orig = game.ui.sortMenu
  game.ui.sortMenu = function(menu, ...)
    if menu and menu.inst and BY_OID[menu.inst.oid] then return end
    return orig(menu, ...)
  end
  game.ui.sc_sort = true
end

-- after a save loads, 'store' is filled in: show it
local function syncLoaded()
  local objs = tn.internals.activeobjs
  if objs == nil then return end
  for i = 1, #objs do
    local o = objs[i]
    if o and BY_OID[o.oid] and o.props and not o.props.loaded_view then
      o.props.store = o.props.store or {}
      o.props.loaded_view = true
      pcall(Crate.refresh, o)
    end
  end
end

-------------------------------------------------------------------------------
-- quick store (Y, the quick store key or the button by the hotbar): also fills
-- the Spore-O-Matic's storage and the Spore, Mud and Mushroom Crates. Shared
-- with the other TinTans mods that have storage: each one adds its machines
-- with qsProvider, and the first mod to see a press sorts the bag for all of
-- them (the newest copy of this code does the sorting).
-- Like the game: only the bag and backpacks (not the hotbar), only within 96
-- of you, and a box that already holds that item gets it first (the nearest
-- one if there are more). If none holds it yet, it goes to the nearest box
-- that takes that kind of item.
-------------------------------------------------------------------------------

local QS = (function()
  local QS_VERSION = 1

  local function qsShared()
    local q = game.tt_qstore
    if q == nil then
      q = { providers = {}, last = -1, version = 0 }
      game.tt_qstore = q
    end
    return q
  end

  local function qsBagSlots()
    local out = {}
    local p = game.g.player
    for s = 1, 30 do
      local ps = p.menu.slots[s]
      if ps then
        if s >= 11 then table.insert(out, ps) end
        if ps.props.item:find('backpack') and ps.props.stats and ps.props.stats.bindex then
          for g = 1, #game.g.gobjects do
            local go = game.g.gobjects[g]
            if go.props and go.props.bindex == ps.props.stats.bindex and go.menu then
              for bs = 1, #go.menu.slots do table.insert(out, go.menu.slots[bs]) end
            end
          end
        end
      end
    end
    return out
  end

  local function qsRun()
    local q = qsShared()
    local now = love.timer.getTime()
    if now - q.last < 0.05 then return end -- (the same press, seen by another mod)
    q.last = now
    local p = game.g.player
    if p == nil or p.menu == nil or p.props.onpad then return end
    local boxes = {}
    for _, prov in pairs(q.providers) do
      if prov.active() then
        for _, o in ipairs(prov.list()) do
          if not o.destroyed then
            local d = tn.util.distance(p.x, p.y, o.x, o.y)
            if d <= 96 then table.insert(boxes, { obj = o, prov = prov, d = d }) end
          end
        end
      end
    end
    if #boxes == 0 then return end
    table.sort(boxes, function(a, b) return a.d < b.d end)
    for _, slot in ipairs(qsBagSlots()) do
      local item, count = slot.props.item, slot.props.count
      local def = item ~= '' and game.g.dictionary[item]
      if item ~= '' and (count > 0 or (def and def.singular)) then -- (one mud shows as 0)
        local to
        for _, b in ipairs(boxes) do
          if b.prov.takes(b.obj, item) and b.prov.holds(b.obj, item) then to = b break end
        end
        if to == nil then
          for _, b in ipairs(boxes) do
            if b.prov.takes(b.obj, item) then to = b break end
          end
        end
        if to then
          local stats = tn.util.copy(slot.props.stats or {})
          to.prov.store(to.obj, item, count, stats)
          slot:call('clear')
          -- the game's little "flies into the box" item
          local faker = game.class.item:new(p.x, p.y, item, 1, stats)
          faker.in_bounds = true
          faker.props.faker = true
          faker.props.target = to.obj
          faker.props.pickup = true
        end
      end
    end
    for _, b in ipairs(boxes) do
      if b.prov.after then pcall(b.prov.after, b.obj) end
    end
  end

  local function qsProvider(name, prov)
    local q = qsShared()
    q.providers[name] = prov
    if q.version < QS_VERSION then
      q.version = QS_VERSION
      q.run = qsRun
    end
  end

  local function qsGo()
    local q = game.tt_qstore
    if q and q.run then
      local ok, err = pcall(q.run)
      if not ok then print('[quick store] ' .. tostring(err)) end
    end
  end

  -- the three ways the game quick stores (run before the game's own, so a
  -- Multicrate holding the same thing doesn't get it first)
  local function qsGamepad(gtype, button)
    if gtype == 'pressed' and button == 'y' and game.g.game_state == 'GAME'
      and game.g.highlighted_menu == nil and game.g.player and not game.g.player.props.onpad then
      qsGo()
    end
  end

  local function qsKey()
    if game.g.game_state == 'GAME' and game.g.highlighted_menu == nil and game.g.highlighted_ui == nil
      and game.g.input and game.g.input:held('TARGET') then
      qsGo()
    end
  end

  local function qsPatchButton()
    local p = game.g.player
    local b = p and p.menu and p.menu.qstore_button
    if b == nil or b.tt_qs then return end
    local orig = b.scripts.click
    b.scripts.click = function(...)
      qsGo()
      if orig then return orig(...) end
    end
    b.tt_qs = true
  end

  return { provider = qsProvider, gamepad = qsGamepad, key = qsKey, patchButton = qsPatchButton }
end)()

-- each crate takes its own kind: spores, Magic Mud or mushrooms
local function addQuickStore()
  QS.provider('storage-crates', {
    active = isActive,
    list = function()
      local out = {}
      tn.util.withObjs(function(o) if BY_OID[o.oid] and o.props and o.props.store then table.insert(out, o) end end)
      return out
    end,
    takes = function(o, item) return accepts(BY_OID[o.oid], item) end,
    holds = function(o, item) return findEntry(o, item) ~= nil end,
    store = function(o, item, count, stats) Crate.absorb(o, item, count, stats) end,
    after = function(o) Crate.refresh(o) end,
  })
end

return {

  load = function(mod_id)
    S.mod_id = mod_id
    for _, c in ipairs(CRATES) do makeClass(c) end
    defineCrates()
    pcall(addQuickStore)
    pcall(buildSprites)
    patchSort()
    pcall(restoreDisguised, BY_OID)
    return true
  end,

  start = function()
    pcall(restoreDisguised, BY_OID)
  end,

  step = function(dt)
    if not tn.internals.sprites['sp_sc_btn'] then pcall(buildSprites) end
    if game.g.game_state == 'GAME' then syncLoaded() end
    pcall(QS.patchButton)
  end,

  gamepad = function(gtype, button)
    if isActive() then QS.gamepad(gtype, button) end
  end,

  key = function()
    if isActive() then pcall(QS.key) end
  end,

  tock = function()
    patchShop()
    patchSort()
  end,

}
