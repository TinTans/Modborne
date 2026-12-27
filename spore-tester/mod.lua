-- Spore Tester
-- A machine for trying out spore pairs before you print them. Nothing in it
-- is real: the spores at the top are just a list of every mushroom you have
-- discovered, and the rest is only a preview.
--  * Top: every spore, with the A N O U R E S / + - x filter.
--  * Below: 3 pairs (slot A over slot B), each with the mushroom it would
--    print (a hybrid, or the plain mushroom for one spore or two of the same).
--  * Right: the magic mud you'd get from those (up to 3) mushrooms, worked
--    out the same way as the game.
-- The active slot (yellow frame) gets the next spore picked at the top, or
-- the next empty slot if it's filled: picking never overwrites a spore.
-- Pair slots: A picks up a spore, A on another slot swaps them (or moves it
-- into an empty one), B puts it back; X empties a slot; the right stick
-- makes it active. While carrying a spore only the 6 pair slots take it.
-- Mouse: click picks up / swaps, right click empties, click on an empty slot
-- (or middle click) makes it active. Your picks are kept (also when you
-- save), and Clear empties all 6.
-- Made at Ribbert's shop from 10 Spore Paper + 5 Logs.

local OID = 'tt_sptester' -- (must not contain 'spore', 'mushroom' or 'powder')
local TRAITS = { 'a', 'n', 'o', 'u', 'r', 'e', 's' }
local MODES = { '+', '-', 'x' }
local BTN = 12
local STEP = 23
local GRID_X, GRID_Y = 6, 32          -- spore list: 6 x 4 (pages only if ever more than 24)
local COLS, ROWS = 6, 4
local PER_PAGE = COLS * ROWS
local PAGE_X = 151                    -- page arrows, right of the list
local CLEAR_W = 30
local W = 176
local CLEAR_X = W - 6 - CLEAR_W
local PAIR_X = { 6, 29, 52 }          -- pairs: 3 columns of slot A over slot B
local A_Y = GRID_Y + ROWS * STEP + 2   -- ... with the mushroom it prints below
local B_Y, RES_Y = A_Y + 23, A_Y + 57
local MUD_X, MUD_Y = 91, A_Y           -- the mud, right of the pairs
local MUD_W, MUD_H = W - 6 - MUD_X, 77
local H = RES_Y + 20 + 6

game.spore_tester = game.spore_tester or {}
local S = game.spore_tester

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

local function L(key, fallback)
  local v = game.g.locale[key]
  if v == nil or v == '' then return fallback or key end
  return v
end

-------------------------------------------------------------------------------
-- effects (the game's order: +/- first, then multipliers, then MAX/MIN, then
-- suppress). Returns trait -> number or 'MAX' / 'MIN' / 'SUPRESS'
-------------------------------------------------------------------------------

local function totals(oids)
  local btotals, mult, fin = {}, {}, {}
  for _, oid in ipairs(oids) do
    local def = game.g.dictionary[oid]
    if def and def.buff_col and def.buff_mod then
      for b = 1, #def.buff_col do
        local t, m = def.buff_col[b], def.buff_mod[b]
        btotals[t] = btotals[t] or 0
        if m == '➕1' then btotals[t] = btotals[t] + 1
        elseif m == '➖1' then btotals[t] = btotals[t] - 1
        elseif m == '*2' or m == '*-1' then mult[#mult + 1] = { t, m }
        else fin[#fin + 1] = { t, m } end
      end
    end
  end
  for _, x in ipairs(mult) do
    if type(btotals[x[1]]) == 'number' then
      btotals[x[1]] = btotals[x[1]] * (x[2] == '*2' and 2 or -1)
    end
  end
  for _, x in ipairs(fin) do
    if x[2] == 'MAX' or x[2] == 'MIN' then btotals[x[1]] = x[2] end
  end
  for _, x in ipairs(fin) do
    if x[2] == 'SUPRESS' then btotals[x[1]] = 'SUPRESS' end
  end
  return btotals
end

-- '+' / '-' / 'x' per trait, for the filter
local function kinds(oids)
  local out = {}
  for t, v in pairs(totals(oids)) do
    if v == 'MAX' then out[t] = '+'
    elseif v == 'MIN' then out[t] = '-'
    elseif v == 'SUPRESS' then out[t] = 'x'
    elseif type(v) == 'number' and v > 0 then out[t] = '+'
    elseif type(v) == 'number' and v < 0 then out[t] = '-'
    end
  end
  -- a multiplier with nothing to multiply still counts as 'x'
  for _, oid in ipairs(oids) do
    local def = game.g.dictionary[oid]
    if def and def.buff_col then
      for b = 1, #def.buff_col do
        local m = def.buff_mod[b]
        if (m == '*2' or m == '*-1') and out[def.buff_col[b]] == nil then out[def.buff_col[b]] = 'x' end
      end
    end
  end
  return out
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

local function matches(mushroom, f)
  if f.trait == nil and f.mode == nil then return true end
  if f.mode == 'x' and hasSpecial({ mushroom }, f.trait) then return true end
  for t, m in pairs(kinds({ mushroom })) do
    if (f.trait == nil or t == 'trait_' .. f.trait) and (f.mode == nil or m == f.mode) then return true end
  end
  return false
end

-- one line per trait, in the game's mud wording
local function effectLines(oids)
  local tot = totals(oids)
  local lines = {}
  for _, tr in ipairs(TRAITS) do
    local key = 'trait_' .. tr
    local v = tot[key]
    local function say(label)
      if type(v) == 'number' and v ~= 0 then
        return label .. ' ' .. (v > 0 and ('+' .. v) or tostring(v))
      elseif v == 'MAX' then return (L('label_modifier_max_sh', '{{TRAIT}} MAX'):gsub('{{TRAIT}}', label))
      elseif v == 'MIN' then return (L('label_modifier_min_sh', '{{TRAIT}} MIN'):gsub('{{TRAIT}}', label))
      elseif v == 'SUPRESS' then return (L('label_modifier_supress_sh', '{{TRAIT}} SUPPRESS'):gsub('{{TRAIT}}', label))
      end
    end
    local label = L('label_' .. key, tr)
    local text = say(label)
    if text then
      lines[#lines + 1] = { text = text, short = say(string.upper(label:sub(1, 1))), color = game.g.colors[key] }
    end
  end
  return lines
end

-------------------------------------------------------------------------------
-- spores and pairs
-------------------------------------------------------------------------------

local function mushroomOf(spore) return (spore:gsub('spore', 'mushroom')) end

local function sporeName(spore)
  local m = mushroomOf(spore)
  return (L('spore_name', '{{MUSHROOM}} Spores'):gsub('{{MUSHROOM}}', L(m .. '_name', m)))
end

local function found()
  local list = {}
  local prog = game.g.progress and game.g.progress.mushrooms or {}
  for n = 1, (game.g.mushroom_total or 24) do
    local p = prog['mushroom' .. n]
    -- found = the mushroom is discovered (what the Predictor lists) or its spores were found
    if (p and (p.discovered == 1 or p.spores == true)) or game.g.dev_see_all then list[#list + 1] = 'spore' .. n end
  end
  return list
end

-- what a row prints, like the Spore Printer: one spore, or two of the same,
-- gives the plain mushroom; two different give a hybrid (first one leads)
local function rowResult(a, b)
  if a == '' then a, b = b, '' end
  if a == '' then return nil end
  if b == a then b = '' end
  return mushroomOf(a), (b ~= '' and mushroomOf(b) or '')
end

local function mudMushrooms(picks)
  local oids = {}
  for r = 1, 3 do
    local m, h = rowResult(picks[r * 2 - 1], picks[r * 2])
    if m then
      oids[#oids + 1] = m
      if h ~= '' then oids[#oids + 1] = h end
    end
  end
  return oids
end

-------------------------------------------------------------------------------
-- sprites: Spore Printer with a magnifying glass, filter buttons, clear button
-------------------------------------------------------------------------------

local GLASS = { -- 7x7, top right corner
  '..aaa..', '.abbba.', 'abccbba', 'abcbbba', 'abbbba.', '.aaaa..', '.....d.',
}
local GLASS2 = { '.......', '.......', '.......', '.......', '.......', '......d', '.......' }
local GCOL = { a = { 31, 38, 37 }, b = { 160, 222, 230 }, c = { 240, 250, 250 }, d = { 125, 96, 70 } }

local function buildSprites()
  if tn.internals.sprites['sp_' .. OID] then return true end
  local pr = tn.internals.sprites['sp_printer']
  local pri = tn.internals.sprites['sp_printer_item']
  if not (pr and pri and pr.frames and pri.frames) then return false end
  local canvas = love.graphics.newCanvas(48 + 32 + BTN * 4 + CLEAR_W * 4, 16)
  canvas:setFilter('nearest', 'nearest')
  love.graphics.push('all')
  love.graphics.setCanvas(canvas)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setShader()
  local function glass(ox, oy)
    for _, art in ipairs({ GLASS, GLASS2 }) do
      for y, row in ipairs(art) do
        for x = 1, #row do
          local c = GCOL[row:sub(x, x)]
          if c then
            love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
            love.graphics.rectangle('fill', ox + 8 + x, oy - 1 + y, 1, 1)
          end
        end
      end
    end
    love.graphics.setColor(1, 1, 1, 1)
  end
  for f = 1, 3 do
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(pr.texture, pr.frames[math.min(f, #pr.frames)], (f - 1) * 16, 0)
    glass((f - 1) * 16, 0)
  end
  for f = 1, 2 do
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(pri.texture, pri.frames[math.min(f, #pri.frames)], 48 + (f - 1) * 16, 0)
    if f == 1 then glass(48, 0) end
  end
  -- 4-frame buttons: normal / hover / on / on + hover
  local fills = { { 0.20, 0.16, 0.13 }, { 0.30, 0.24, 0.19 }, { 0.85, 0.72, 0.38 }, { 0.95, 0.84, 0.50 } }
  local function button(x0, w)
    for f = 1, 4 do
      local ox = x0 + (f - 1) * w
      love.graphics.setColor(0.10, 0.08, 0.06, 1)
      love.graphics.rectangle('fill', ox + 1, 0, w - 2, BTN)
      love.graphics.rectangle('fill', ox, 1, w, BTN - 2)
      love.graphics.setColor(fills[f][1], fills[f][2], fills[f][3], 1)
      love.graphics.rectangle('fill', ox + 1, 1, w - 2, BTN - 2)
    end
  end
  button(80, BTN)
  button(80 + BTN * 4, CLEAR_W)
  love.graphics.pop()
  tn.internals.textures['sptester_tex'] = { id = 'sptester_tex', image = canvas }
  tn.class.sprite:new('sp_' .. OID, 'sptester_tex', 0, 0, 16, 16, 3)
  tn.class.sprite:new('sp_' .. OID .. '_item', 'sptester_tex', 48, 0, 16, 16, 2)
  tn.class.sprite:new('sp_tt_spt_btn', 'sptester_tex', 80, 0, BTN, BTN, 4)
  tn.class.sprite:new('sp_tt_spt_clear', 'sptester_tex', 80 + BTN * 4, 0, CLEAR_W, BTN, 4)
  return true
end

-------------------------------------------------------------------------------
-- dictionary + text
-------------------------------------------------------------------------------

local function define()
  game.g.dictionary[OID] = {
    oid = OID,
    category = 'mushrooms',
    tools = { 'mouse', 'hammer' },
    hp = { 2, 2 },
    depth = -2,
    placeable = OID,
    ground = { 'grass', 'floor', 'inside', 'water', 'mud' },
    dynamic = true,
    frogspot = { { 2, -3 }, { 3, -3 } },
    menu = {
      w = W, h = H, type = 'sp_menu4',
      slots = {},
      help = {
        { GRID_X, 16, PAGE_X + BTN - GRID_X, GRID_Y + ROWS * STEP - 19, 2, 'green' },
        { PAIR_X[1], A_Y, 66, 43, 3, 'blue' },
        { PAIR_X[1], RES_Y, 66, 20, 4, 'orange' },
        { MUD_X, MUD_Y, MUD_W, MUD_H, 5, 'red' },
      }
    },
    antifreeze = true,
    recipe = { 1, { 'spaper', 10 }, { 'log', 5 }, { '', 0 } },
  }
  local Lc = game.g.locale
  Lc[OID .. '_name'] = 'Spore Tester'
  Lc[OID .. '_tooltip'] = 'Try out spore pairs and see the hybrids and magic mud they would make. Nothing in it is real.'
  Lc[OID .. '_help2'] = 'Every spore you have found, with a filter (pick one to put it in the selected slot)'
  Lc[OID .. '_help3'] = 'Spore pairs: pick a slot, then a spore'
  Lc[OID .. '_help4'] = 'What each pair would print'
  Lc[OID .. '_help5'] = 'The magic mud those mushrooms would make'
end

-------------------------------------------------------------------------------
-- the machine
-------------------------------------------------------------------------------

local function textW(label)
  local ok, w = pcall(function() return tn.internals.font_char_active:getWidth(label) - 1 end)
  if ok then return w end
  return #label * 5
end

local function frame(x, y, w, h, col)
  love.graphics.setColor(col[1] / 255, col[2] / 255, col[3] / 255, 1)
  love.graphics.rectangle('fill', x, y - 1, w, 1)
  love.graphics.rectangle('fill', x, y + h, w, 1)
  love.graphics.rectangle('fill', x - 1, y, 1, h)
  love.graphics.rectangle('fill', x + w, y, 1, h)
  love.graphics.setColor(1, 1, 1, 1)
end

-- the game's white gamepad focus box (as on chest slots)
local function focus(ui, sx, sy, w, h)
  if not (game.g.gamepad and game.g.highlighted_ui == ui) then return end
  if w == 20 and h == 20 then
    tn.draw.sprite('sp_gp_slothl', 1, sx + 1, sy + 1)
  else
    frame(sx, sy, w, h, { 255, 255, 255 })
  end
end

local Tester = {}
local makePageButton

local function pages(obj) return math.max(1, math.ceil(#obj.props.list / PER_PAGE)) end

-- fill the spore list for the current filter
function Tester.refresh(obj)
  local f = obj.props.filter
  local list = {}
  for _, sp in ipairs(found()) do
    if matches(mushroomOf(sp), f) then list[#list + 1] = sp end
  end
  obj.props.list = list
  if (obj.props.page or 1) > pages(obj) then obj.props.page = 1 end
  for _, ui in ipairs(obj.page_uis or {}) do ui.visible = pages(obj) > 1 end
end

local function makeFilterButton(obj, x, kind, value)
  local ui = tn.class.ui:new(x, 16, 'sp_tt_spt_btn', obj.menu, 'spt_filter')
  ui.scripts.click = function(self)
    local f = obj.props.filter
    if kind == 'trait' then
      if f.trait == value then f.trait = nil else f.trait = value end
    else
      if f.mode == value then f.mode = nil else f.mode = value end
    end
    game.g.audio:call('play', 'click')
    obj.props.page = 1
    Tester.refresh(obj)
  end
  ui.scripts.draw = function(self)
    local f = obj.props.filter
    local on = (kind == 'trait' and f.trait == value) or (kind == 'mode' and f.mode == value)
    self.sprite_frame = on and 3 or 1
    local sx, sy = self:drawself()
    local label, color, top, h
    if kind == 'trait' then
      label = string.upper(L('label_trait_' .. value, value):sub(1, 1))
      color = game.g.colors['trait_' .. value]
      top, h = 3, 7
    else
      label = value
      color = { 255, 255, 255, 1 }
      if value == '+' then top, h = 6, 3 elseif value == '-' then top, h = 7, 1 else top, h = 5, 5 end
    end
    if on then color = { 40, 25, 12, 1 } end
    tn.draw.text(label, sx + math.floor((BTN - textW(label)) / 2), sy + math.floor((BTN - h) / 2) - top, color)
    focus(self, sx, sy, BTN, BTN)
  end
  ui.scripts.tooltip = function()
    if kind == 'trait' then return { title = 'Filter by trait', desc = L('label_trait_' .. value, value), key = value } end
    local names = { ['+'] = 'Increases', ['-'] = 'Decreases', x = 'Multiplies or other' }
    return { title = 'Filter by effect', desc = names[value], key = value }
  end
end

-- previous / next page of spores
makePageButton = function(obj, y, dir)
  local ui = tn.class.ui:new(PAGE_X, y, 'sp_tt_spt_btn', obj.menu, 'spt_page')
  obj.page_uis = obj.page_uis or {}
  table.insert(obj.page_uis, ui)
  ui.visible = false
  ui.scripts.click = function(self)
    local n = pages(obj)
    if n < 2 then return end
    obj.props.page = (((obj.props.page or 1) - 1 + dir) % n) + 1
    game.g.audio:call('play', 'click')
  end
  ui.scripts.draw = function(self)
    self.sprite_frame = 1
    local sx, sy = self:drawself()
    local label = dir < 0 and '«' or '»'
    local col = pages(obj) > 1 and { 255, 255, 255, 1 } or { 110, 95, 85, 1 }
    tn.draw.text(label, sx + math.floor((BTN - textW(label)) / 2), sy + 2 - 3, col)
    focus(self, sx, sy, BTN, BTN)
  end
  ui.scripts.tooltip = function()
    local t = 'Page ' .. (obj.props.page or 1) .. ' / ' .. pages(obj)
    return { title = dir < 0 and 'Previous page' or 'Next page', desc = t, key = t }
  end
end

-- picking a spore never overwrites one: it goes into the active slot if
-- that's empty, else the next empty slot after it (nil: all 6 are full)
local function nextEmpty(obj, from)
  for k = 0, 5 do
    local p = ((from - 1 + k) % 6) + 1
    if obj.props.picks[p] == '' then return p end
  end
end

-- one of the spores at the top
local function makeListButton(obj, i)
  local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
  local ui = tn.class.ui:new(GRID_X + col * STEP, GRID_Y + row * STEP, 'sp_button_select', obj.menu, 'spt_spore')
  local function spore() return obj.props.list[((obj.props.page or 1) - 1) * PER_PAGE + i] end
  ui.scripts.click = function(self)
    if S.carry then return end -- carrying a spore: only the pair slots take it
    local sp = spore()
    if sp == nil then return end
    local t = nextEmpty(obj, obj.props.target)
    if t == nil then return end -- all full: empty a slot first
    obj.props.picks[t] = sp
    obj.props.target = nextEmpty(obj, (t % 6) + 1) or t
    game.g.audio:call('play', 'click')
  end
  ui.scripts.draw = function(self)
    local sx, sy = self:drawself()
    local sp = spore()
    if sp and tn.internals.sprites['sp_' .. sp .. '_item'] then
      tn.draw.sprite('sp_' .. sp .. '_item', 1, sx + 2, sy + 2)
    end
    focus(self, sx, sy, 20, 20)
  end
  ui.scripts.tooltip = function()
    local sp = spore()
    if sp == nil then
      return { title = 'Spore Tester', desc = #found() == 0 and 'Spores you find will show up here.' or 'No more spores match the filter.' }
    end
    -- (key: the game only rebuilds a tooltip when its key changes)
    local t = nextEmpty(obj, obj.props.target)
    local desc = t and ('Puts it in slot ' .. t .. '.')
      or ('All 6 slots are full: empty one first (' .. (game.g.gamepad and 'X' or 'right click') .. ').')
    return { title = sporeName(sp), desc = desc, mushrooms = { mushroomOf(sp) }, key = sp .. tostring(t) .. (game.g.gamepad and 'g' or 'm') }
  end
end

-- one of the 6 pair slots
local function setActive(obj, p)
  obj.props.target = p
  game.g.audio:call('play', 'click')
end

local function emptySlot(obj, p)
  if S.carry and S.carry.obj == obj and S.carry.p == p then S.carry = nil end
  if obj.props.picks[p] == '' then return end
  obj.props.picks[p] = ''
  obj.props.target = p -- the next spore picked goes here
  game.g.audio:call('play', 'click')
end

local function makePairSlot(obj, p)
  local r = math.ceil(p / 2)
  local ui = tn.class.ui:new(PAIR_X[r], (p % 2 == 1) and A_Y or B_Y, 'sp_menu_slot', obj.menu, 'spt_pair')
  ui.spt_obj, ui.spt_pair = obj, p
  ui.scripts.click = function(self)
    if game.g.gamepad and S.retrigger then return end -- A held down: not a new press
    local c = S.carry
    if c and c.obj == obj then
      -- put the carried spore here, swapping with what's here (or back where it was)
      if c.p ~= p then
        local picks = obj.props.picks
        picks[c.p], picks[p] = picks[p], picks[c.p]
      end
      S.carry = nil
      game.g.audio:call('play', 'click')
    elseif obj.props.picks[p] ~= '' then
      S.carry = { obj = obj, p = p }
      game.g.audio:call('play', 'click')
    elseif not game.g.gamepad then
      setActive(obj, p) -- mouse: click an empty slot to make it active
    end
  end
  ui.scripts.draw = function(self)
    local sx, sy = self:drawself()
    local sp = obj.props.picks[p]
    if sp ~= '' and tn.internals.sprites['sp_' .. sp .. '_item'] then
      local carried = S.carry and S.carry.obj == obj and S.carry.p == p
      if carried then love.graphics.setColor(1, 1, 1, 0.35) end
      tn.draw.sprite('sp_' .. sp .. '_item', 1, sx + 2, sy + 2)
      love.graphics.setColor(1, 1, 1, 1)
    end
    if obj.props.target == p then frame(sx, sy, 20, 20, { 250, 210, 70 }) end
    focus(self, sx, sy, 20, 20)
  end
  ui.scripts.tooltip = function()
    local sp = obj.props.picks[p]
    local pad = game.g.gamepad
    local active = obj.props.target == p
    local c = S.carry and S.carry.obj == obj and S.carry or nil
    local key = 'p' .. p .. sp .. (active and 'a' or '') .. (c and ('c' .. c.p) or '') .. (pad and 'g' or 'm')
    if c then
      local what = c.p == p and 'Put it back.' or (sp == '' and 'Move it here.' or 'Swap them.')
      local back = pad and ' B: put it back.' or ' Right click: put it back.'
      if c.p == p then back = '' end
      return { title = sporeName(obj.props.picks[c.p]), desc = (pad and 'A: ' or 'Click: ') .. what .. back, key = key }
    end
    if sp == '' then
      local desc
      if active then desc = 'Active: pick a spore at the top.'
      else desc = pad and 'Right stick: make it the active slot.' or 'Click to make it the active slot.' end
      return { title = 'Empty slot', desc = desc, key = key }
    end
    local desc
    if pad then
      desc = 'A: pick it up to swap. X: empty it.' .. (active and '' or ' Right stick: make it active.')
    else
      desc = 'Click: pick it up to swap. Right click: empty it.' .. (active and '' or ' Middle click: make it active.')
    end
    return { title = sporeName(sp), desc = desc, mushrooms = { mushroomOf(sp) }, key = key }
  end
end

-- the carried spore, drawn by the cursor
local function drawCarry()
  local c = S.carry
  if c == nil then return end
  local obj = c.obj
  if obj.destroyed or not obj.menu.is_open or obj.props.picks[c.p] == '' then S.carry = nil; return end
  local spr = 'sp_' .. obj.props.picks[c.p] .. '_item'
  if not tn.internals.sprites[spr] then return end
  local x, y
  if game.g.gamepad then
    local hl = game.g.highlighted_ui
    if hl == nil or hl.getMenu == nil or hl:getMenu() ~= obj.menu then return end
    x = math.floor(hl.x - game.g.camera.draw_x) + 8
    y = math.floor(hl.y - game.g.camera.draw_y) - 8
  else
    x, y = math.floor(game.g.mouse.x) - 8, math.floor(game.g.mouse.y) - 8
  end
  tn.draw.sprite(spr, 1, x, y)
end

-- buttons on a pair slot: X / right click empties, right stick / middle
-- click makes it active
local function pairUnder()
  local hl = game.g.highlighted_ui
  if hl and hl.spt_pair and hl.spt_obj and not hl.spt_obj.destroyed and hl.spt_obj.menu.is_open then return hl end
end

local function onGamepad(gtype, button)
  if button == 'a' then
    if gtype == 'pressed' then
      S.retrigger = S.a_down == true -- the game repeats a held A as new presses
      S.a_down = true
    elseif gtype == 'released' then
      S.a_down, S.retrigger = false, false
    end
    return
  end
  if gtype ~= 'pressed' or not isActive() or game.g.game_state ~= 'GAME' then return end
  if button == 'b' and S.carry then
    -- put the spore back and keep the tester open: the game closes an open
    -- picker on B and returns to its parent, so hand it one that does nothing
    local menu = S.carry.obj.menu
    S.carry = nil
    game.g.audio:call('play', 'click')
    game.g.highlighted_menu = { oid = 'picker', close = function() end,
      props = { parent = menu, target = game.g.highlighted_ui } }
    return
  end
  local ui = pairUnder()
  if ui == nil then return end
  if button == 'x' then emptySlot(ui.spt_obj, ui.spt_pair)
  elseif button == 'rightstick' then setActive(ui.spt_obj, ui.spt_pair) end
end

local function onMouse(mtype, btn, phase)
  if phase ~= 'before' or mtype ~= 'pressed' or not isActive() or game.g.game_state ~= 'GAME' then return end
  if btn == 2 and S.carry then
    S.carry = nil -- right click: put the spore back
    game.g.audio:call('play', 'click')
    return
  end
  local ui = pairUnder()
  if ui == nil then return end
  if btn == 2 then emptySlot(ui.spt_obj, ui.spt_pair)
  elseif btn == 3 then setActive(ui.spt_obj, ui.spt_pair) end
end

-- each effect of each mushroom, worded like the game's hybrid tooltips
local MOD_KEYS = { ['*2'] = 'label_modifier_tt', ['*-1'] = 'label_modifier_tmo', SUPRESS = 'label_modifier_ts',
  MIN = 'label_modifier_mini', MAX = 'label_modifier_maxi' }
local function hybridLines(oids)
  local lines = {}
  for _, oid in ipairs(oids) do
    local def = game.g.dictionary[oid]
    if def and def.buff_col and def.buff_mod then
      for b = 1, #def.buff_col do
        local col, mod = def.buff_col[b], def.buff_mod[b]
        local trait = L('label_' .. col, col)
        local line = trait .. ' ' .. mod
        if MOD_KEYS[mod] then line = L(MOD_KEYS[mod], '{{TRAIT}} ' .. mod):gsub('{{TRAIT}}', trait) end
        if game.g.language == 'cn' or game.g.language == 'jp' then
          line = line:gsub('➕', '+'):gsub('➖', '-'):gsub('%*', 'x')
        end
        lines[#lines + 1] = { text = line, color = game.g.colors[col] }
      end
    end
  end
  return lines
end

-- what a row would print
local function makeResult(obj, r)
  local ui = tn.class.ui:new(PAIR_X[r], RES_Y, 'sp_menu_slot', obj.menu, 'spt_result')
  ui.sprite_frame = 5
  ui.scripts.draw = function(self)
    local sx, sy = self:drawself()
    focus(self, sx, sy, 20, 20)
    local m, h = rowResult(obj.props.picks[r * 2 - 1], obj.props.picks[r * 2])
    if m == nil then return end
    if game.g.colors[m] then
      tn.draw.sprite('sp_' .. m .. '_item', 1, sx + 2, sy + 2)
      if h ~= '' and game.g.colors[h] then
        tn.draw.color(game.g.colors[h][3])
        tn.draw.sprite('sp_' .. m .. '_hybrid_item', 1, sx + 2, sy + 2)
        tn.draw.color()
      end
    end
  end
  ui.scripts.tooltip = function()
    local m, h = rowResult(obj.props.picks[r * 2 - 1], obj.props.picks[r * 2])
    if m == nil then return { title = 'Nothing yet', desc = 'Put one or two spores in this pair.', key = 'r' .. r } end
    local name = L(m .. '_name', m)
    if h ~= '' then
      -- the game lists a hybrid's effects one by one (x2 stays x2); given two
      -- mushrooms in a tooltip it would add them up like a mud instead
      return { title = (L('hmushroom_name', '{{MUSHROOM1}} Hybrid'):gsub('{{MUSHROOM1}}', name)),
        desc = 'Preview only: ' .. name .. ' + ' .. L(h .. '_name', h), extra = hybridLines({ m, h }), key = 'r' .. r .. m .. h }
    end
    return { title = name, desc = 'Preview only (one spore, or two of the same, prints the plain mushroom).', mushrooms = { m }, key = 'r' .. r .. m }
  end
end

local function makeClear(obj)
  local ui = tn.class.ui:new(CLEAR_X, 16, 'sp_tt_spt_clear', obj.menu, 'spt_clear')
  ui.scripts.click = function(self)
    if S.carry then return end
    for p = 1, 6 do obj.props.picks[p] = '' end
    obj.props.target = 1
    S.carry = nil
    game.g.audio:call('play', 'click')
  end
  ui.scripts.draw = function(self)
    local sx, sy = self:drawself()
    tn.draw.text('Clear', sx + math.floor((CLEAR_W - textW('Clear')) / 2), sy + 2 - 3, { 255, 255, 255, 1 })
    focus(self, sx, sy, CLEAR_W, BTN)
  end
  ui.scripts.tooltip = function() return { title = 'Clear', desc = 'Empty all 6 slots.' } end
end

-- hover the mud to get the game's own wording of the effects
local function makeMud(obj)
  local ui = tn.class.ui:new(MUD_X, MUD_Y, 'sp_tt_spt_btn', obj.menu, 'spt_mud')
  ui.width, ui.height = MUD_W - 1, MUD_H - 1
  if ui.bbox then ui.bbox.r, ui.bbox.b, ui.bbox.w, ui.bbox.h = MUD_W - 1, MUD_H - 1, MUD_W - 1, MUD_H - 1 end
  ui.scripts.draw = function(self)
    local sx, sy = math.floor(self.x - game.g.camera.draw_x), math.floor(self.y - game.g.camera.draw_y)
    focus(self, sx, sy, MUD_W, MUD_H)
  end
  ui.scripts.tooltip = function()
    local oids = mudMushrooms(obj.props.picks)
    local title = L('magicmud_name', 'Magic Mud')
    if #oids == 0 then return { title = title, desc = 'Put spores in the pairs to see the mud they would make.', key = 'mud' } end
    return { title = title, desc = 'Preview only.', mushrooms = oids, key = 'mud' .. table.concat(oids, ',') }
  end
end

local GREY = { 170, 160, 140, 1 }

-- the mud icon, coloured like the game does it: one kind of powder (same
-- mushroom, same hybrid) gives that mushroom's mud, mixed powders give the
-- blend with a dot per mushroom
local DOTS = { { 8, 8 }, { 11, 7 }, { 10, 9 } }
local function drawMud(picks, x, y)
  tn.draw.sprite('sp_magicmud_item', 1, x, y)
  local rows, kinds = {}, {}
  for r = 1, 3 do
    local m, h = rowResult(picks[r * 2 - 1], picks[r * 2])
    if m then
      rows[#rows + 1] = m
      kinds[m .. '_' .. h] = true
    end
  end
  if #rows == 0 then return end
  local n = 0
  for _ in pairs(kinds) do n = n + 1 end
  if n == 1 and tn.internals.sprites['sp_magicmud_' .. rows[1]] then
    tn.draw.sprite('sp_magicmud_' .. rows[1], 1, x, y)
    return
  end
  for i, m in ipairs(rows) do
    if game.g.colors[m] then
      tn.draw.color(game.g.colors[m][2])
      tn.draw.sprite('sp_pixel', 1, x - 2 + DOTS[i][1], y - 2 + DOTS[i][2])
      tn.draw.color()
    end
  end
end

local function mdraw(menu, mx, my, bg)
  local obj = menu.inst
  if obj == nil then return end
  local picks = obj.props.picks
  if bg == true then
    for r = 1, 3 do
      local x = PAIR_X[r]
      local on = picks[r * 2 - 1] ~= '' or picks[r * 2] ~= ''
      if tn.internals.sprites['sp_predictor_plus'] then tn.draw.sprite('sp_predictor_plus', 1, mx + x + 9, my + A_Y + 20) end
      -- down arrow from the pair to what it prints (rotated: drawn from its top right)
      tn.draw.sprite('sp_gui_progress_bg', on and 1 or 2, mx + x + 15, my + B_Y + 21, math.pi / 2, 13, 10)
      tn.draw.sprite('sp_ui_arrow1w', 1, mx + x + 15, my + B_Y + 21, math.pi / 2)
    end
    -- arrow from the mushrooms to the mud
    local on = #mudMushrooms(picks) > 0
    tn.draw.sprite('sp_gui_progress_bg', on and 1 or 2, mx + PAIR_X[3] + 22, my + RES_Y + 5, 0, 13, 10)
    tn.draw.sprite('sp_ui_arrow1w', 1, mx + PAIR_X[3] + 22, my + RES_Y + 5)
    tn.draw.slice('sp_tooltip', 1, mx + MUD_X, my + MUD_Y, MUD_W, MUD_H)
    return
  end
  drawMud(picks, mx + MUD_X + 3, my + MUD_Y + 2)
  local oids = mudMushrooms(picks)
  local lines = effectLines(oids)
  local tx, ty = mx + MUD_X + 4, my + MUD_Y + 19
  if #oids == 0 then
    tn.draw.text('No mud yet', tx, ty, GREY)
  elseif #lines == 0 then
    tn.draw.text('Does nothing', tx, ty, GREY)
  else
    -- full trait names if they all fit, else just the trait letters
    local short = false
    for _, ln in ipairs(lines) do
      if textW(ln.text) > MUD_W - 7 then short = true end
    end
    for i, ln in ipairs(lines) do
      tn.draw.text(short and ln.short or ln.text, tx, ty + (i - 1) * 8, ln.color)
    end
  end
end

-------------------------------------------------------------------------------
-- saving: the game loads a save before mods, so the tester is saved looking
-- like a Multicrate (data.tt_real) and turned back into itself on load. It
-- holds no real items, so with the mod off you just get an empty Multicrate.
-------------------------------------------------------------------------------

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
      for s = 1, 60 do d.slots[s] = { item = '', count = 0, stats = {} } end
    end
    return d
  end
  obj.tt_disguised = true
end

local function restoreDisguised()
  local file = game.g.settings and game.g['file_' .. tostring(game.g.settings.file)]
  if type(file) ~= 'table' or type(file.objs) ~= 'table' then return end
  for _, saved in ipairs(file.objs) do
    if type(saved.data) == 'table' and saved.data.tt_real == OID and game.class[OID] then
      for _, o in pairs(tn.internals.objs) do
        if o.oid == saved.oid and not o.destroyed and o.x == saved.x and o.y == saved.y
        and o.layer == saved.layer and o.class == 'MENUOBJ' then
          if o.menu and o.menu.is_open then o.menu:close() end
          o:destroy()
          local copy = {}
          for k, v in pairs(saved) do copy[k] = v end
          copy.oid = OID
          copy.slots = nil
          local inst = game.class[OID]:new(saved.x, saved.y, game.g.dictionary[OID], saved.layer)
          inst:call('load', copy)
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
    obj:define({ picks = { '', '', '', '', '', '' }, target = 1, filter = {}, list = {}, page = 1 })
    obj.skeys = { 'picks' }
    obj.menu.label = 'SPORE TESTER'
    for i, t in ipairs(TRAITS) do makeFilterButton(obj, GRID_X + (i - 1) * 13, 'trait', t) end
    for i, m in ipairs(MODES) do makeFilterButton(obj, GRID_X + 7 * 13 + 2 + (i - 1) * 13, 'mode', m) end
    makePageButton(obj, GRID_Y + 4, -1)
    makePageButton(obj, GRID_Y + STEP + 4, 1)
    for i = 1, COLS * ROWS do makeListButton(obj, i) end
    for p = 1, 6 do makePairSlot(obj, p) end
    for r = 1, 3 do makeResult(obj, r) end
    makeClear(obj)
    makeMud(obj)
    obj.menu.scripts.draw = mdraw
    disguiseSave(obj)
    return obj
  end,
  -- the menu opened or closed: show newly found spores
  change = function(self)
    if type(self.props.picks) ~= 'table' then self.props.picks = { '', '', '', '', '', '' } end
    for p = 1, 6 do
      if type(self.props.picks[p]) ~= 'string' then self.props.picks[p] = '' end
    end
    Tester.refresh(self)
  end,
}

-------------------------------------------------------------------------------
-- gamepad: the game only lines up moves for buttons at the exact same x, so
-- in the tester pick the nearest button in that direction, nearest row first
-------------------------------------------------------------------------------

local function patchNav()
  if S.nav_patched or game.ui == nil or game.ui.findUI == nil then return end
  local orig = game.ui.findUI
  game.ui.findUI = function(menu, direction, additional)
    local cur = game.g.highlighted_ui
    local cmenu = cur and cur.getMenu and cur:getMenu()
    if not (cmenu and cmenu.inst and cmenu.inst.oid == OID and isActive()) then
      return orig(menu, direction, additional)
    end
    local function centre(u)
      return u.x + u.bbox.l + u.bbox.w / 2, u.y + u.bbox.t + u.bbox.h / 2
    end
    local cx, cy = centre(cur)
    local best, best_score = nil, nil
    local carrying = S.carry and S.carry.obj == cmenu.inst -- only the 6 pair slots
    for _, u in ipairs(cmenu.ui) do
      if u ~= cur and u.visible and u.bbox and (not carrying or u.spt_pair) then
        local ux, uy = centre(u)
        local along, across
        if direction == 'down' then along, across = u.y - cur.y, math.abs(ux - cx)
        elseif direction == 'up' then along, across = cur.y - u.y, math.abs(ux - cx)
        elseif direction == 'right' then along, across = u.x - cur.x, math.abs(uy - cy)
        else along, across = cur.x - u.x, math.abs(uy - cy) end
        if along > 0 then
          local score = along + across * 2
          if best_score == nil or score < best_score then best, best_score = u, score end
        end
      end
    end
    if best then return best end
    if carrying then return cur end -- stay put rather than leave the pairs
    return orig(menu, direction, additional) -- off the edge: to your bag etc.
  end
  S.nav_patched = true
end

-------------------------------------------------------------------------------
-- Ribbert's shop (or Mudcow Core's, if it's on)
-------------------------------------------------------------------------------

local function shopAdd(npc, oid)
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
    if game.g.mudcow.shops['tintans_spore_tester'] == nil then
      game.g.mudcow.shops['tintans_spore_tester'] = function(api)
        api.add('ribbert', 'machine', { item = OID, craft = { { 'spaper', 10 }, { 'log', 5 } } })
      end
    end
    return
  end
  pcall(shopAdd, game.g.npc2, OID)
end

-------------------------------------------------------------------------------

return {
  load = function(mod_id)
    S.mod_id = mod_id
    define()
    pcall(buildSprites)
    pcall(restoreDisguised)
    return true
  end,
  start = function()
    pcall(restoreDisguised)
  end,
  step = function()
    if not tn.internals.sprites['sp_' .. OID] then pcall(buildSprites) end
    local c = S.carry
    if c and (c.obj.destroyed or not c.obj.menu.is_open) then S.carry = nil end
  end,
  draw = function(dtype)
    if dtype == 'ui' and isActive() then pcall(drawCarry) end
  end,
  gamepad = function(gtype, button)
    local ok, err = pcall(onGamepad, gtype, button)
    if not ok then print('[Spore Tester] ' .. tostring(err)) end
  end,
  mouse = function(mtype, btn, phase)
    local ok, err = pcall(onMouse, mtype, btn, phase)
    if not ok then print('[Spore Tester] ' .. tostring(err)) end
  end,
  tock = function()
    patchShop()
    pcall(patchNav)
  end,
}
