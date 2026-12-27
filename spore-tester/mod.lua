-- Spore Tester
-- A machine for trying out spore pairs before you print them. Nothing in it
-- is real: the spore list is just every mushroom you have discovered, and
-- the rest is only a preview.
--  * Left (where your inventory usually is; it's put away while the tester
--    is open): every spore you've found, filtered by the A N O U R E S /
--    + - x buttons down its right side.
--  * Tester: 3 pairs (slot A over slot B), each with the mushroom it would
--    print (a hybrid, or the plain mushroom for one spore or two of the same),
--    and the magic mud you'd get from those (up to 3) mushrooms, worked out
--    the same way as the game.
-- Controls like your inventory: A / click picks up a spore (from the list or
-- a pair slot) and puts it in a slot, swapping with what's there; A on the
-- list drops it. X / shift click on the list puts the spore in the next empty
-- slot (yellow frame); X / shift click on a slot empties it. B / right click
-- puts the carried spore back. Your picks are kept (also when you save), and
-- Clear empties all 6.
-- Made at Ribbert's shop from 10 Spore Paper + 5 Logs.

local OID = 'tt_sptester' -- (must not contain 'spore', 'mushroom' or 'powder')
local TRAITS = { 'a', 'n', 'o', 'u', 'r', 'e', 's' }
local MODES = { '+', '-', 'x' }
local BTN = 12
local STEP = 23
-- (the same layout as the Spore-O-Matic's Spores page)
local CLEAR_W = 30
local W = 199                          -- (wider goes under the Steam Deck button hints)
local CLEAR_X = 6                      -- (Clear: right above the pairs)
local PAIR_X = { 6, 29 }               -- pairs: a row each, slot A then slot B,
local ROW_Y = { 32, 55, 78 }
local ARROW_X, RES_X = 52, 67          -- ... then an arrow to the mushroom it prints
local MUD_X, MUD_Y = 93, 16            -- the mud, right of the pairs (up to the top:
local MUD_W, MUD_H = W - 6 - MUD_X, 88 -- room for all 7 traits)
local H = 110
local LIST_COLS, LIST_ROWS = 5, 6     -- the spore list window
local FILTER_X = 6 + LIST_COLS * STEP - 2 -- ... with the filter down its right
-- (136 wide: on the Steam Deck the game puts the machine at x 139)
local LIST_W = FILTER_X + BTN + 5
local LIST_H = 6 + LIST_ROWS * STEP + 3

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

-- the window without the dark item strip along its bottom: its
-- top, light body and bottom edge only (rows 0-37 and 67-68 of the 9 x 69
-- frames), 9 x 40, the same 9-slice. Drawn again when the game swaps its
-- sprite sheet for the dream.
local PLAIN = {}
local function drawPlain(p)
  local tex = p.src.frames[1].texture
  local tw, th = tex:getDimensions()
  love.graphics.push('all')
  love.graphics.setCanvas(p.canvas)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setShader()
  love.graphics.setBlendMode('replace')
  love.graphics.setColor(1, 1, 1, 1)
  for f = 1, 2 do
    local vx, vy = p.src.frames[f].tl.frames[1]:getViewport()
    love.graphics.draw(tex, love.graphics.newQuad(vx, vy, 9, 38, tw, th), (f - 1) * 9, 0)
    love.graphics.draw(tex, love.graphics.newQuad(vx, vy + 67, 9, 2, tw, th), (f - 1) * 9, 38)
  end
  love.graphics.pop()
  p.world = game.g.world
end

local function plainFrame(src)
  local id = 'sp_tt_spt_' .. src
  local p = PLAIN[id]
  if p then
    if p.world ~= game.g.world then pcall(drawPlain, p) end
    return id
  end
  local s = tn.internals.sprites[src]
  if type(s) ~= 'table' or not s.slice or type(s.frames[2]) ~= 'table' or not s.frames[2].tl then return nil end
  local ok = pcall(function()
    p = { src = s, canvas = love.graphics.newCanvas(18, 40) }
    p.canvas:setFilter('nearest', 'nearest')
    drawPlain(p)
    tn.internals.textures[id .. '_tex'] = { id = id .. '_tex', image = p.canvas }
    tn.class.sprite:new(id, id .. '_tex', 0, 0, 9, 40, 2, { 14, 4, 25, 4, 1, 1 })
  end)
  if not ok then return nil end
  PLAIN[id] = p
  return id
end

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
        { PAIR_X[1], ROW_Y[1], 43, 66, 3, 'blue' },
        { RES_X, ROW_Y[1], 20, 66, 4, 'orange' },
        { MUD_X, MUD_Y, MUD_W, MUD_H, 5, 'red' },
      }
    },
    antifreeze = true,
    recipe = { 1, { 'spaper', 10 }, { 'log', 5 }, { '', 0 } },
  }
  local Lc = game.g.locale
  Lc[OID .. '_name'] = 'Spore Tester'
  Lc[OID .. '_tooltip'] = 'Try out spore pairs and see the hybrids and magic mud they would make. Nothing in it is real.'
    Lc[OID .. '_help3'] = 'Spore pairs (one row each): put spores in them from the list'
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

local function click() game.g.audio:call('play', 'click') end

-- fill the spore list for the current filter
function Tester.refresh(obj)
  local f = obj.props.filter
  local list = {}
  for _, sp in ipairs(found()) do
    if matches(mushroomOf(sp), f) then list[#list + 1] = sp end
  end
  obj.props.list = list
end

local function makeFilterButton(obj, y, kind, value)
  local ui = tn.class.ui:new(FILTER_X, y, 'sp_tt_spt_btn', obj.spt_list, 'spt_filter')
  ui.scripts.click = function(self)
    local f = obj.props.filter
    if kind == 'trait' then
      if f.trait == value then f.trait = nil else f.trait = value end
    else
      if f.mode == value then f.mode = nil else f.mode = value end
    end
    click()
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

-- the next empty pair slot (yellow frame), or nil if all 6 are full
local function nextEmpty(obj)
  for p = 1, 6 do
    if obj.props.picks[p] == '' then return p end
  end
end

-- the spore you're carrying: { obj, sp, from = the pair slot it came from }
local function carrying(obj) return S.carry and S.carry.obj == obj and S.carry or nil end

-- put the carried spore back where it came from (or just drop it)
local function putBack()
  local c = S.carry
  S.carry = nil
  if c == nil then return end
  if c.from and not c.obj.destroyed and c.obj.props.picks[c.from] == '' then c.obj.props.picks[c.from] = c.sp end
end

local function isShift()
  if game.g.input:held('SHIFT') then return true end
  return false
end

-- one spore in the list
local function makeListSlot(obj, i)
  local lm = obj.spt_list
  local ui = tn.class.ui:new(6 + ((i - 1) % LIST_COLS) * STEP, 6 + math.floor((i - 1) / LIST_COLS) * STEP, 'sp_menu_slot', lm, 'spt_spore')
  ui.spt_obj, ui.spt_list = obj, i
  local function spore() return obj.props.list[i] end
  -- X / shift click: into the next empty slot
  ui.spt_x = function()
    local sp = spore()
    local t = nextEmpty(obj)
    if sp == nil or t == nil or carrying(obj) then return end
    obj.props.picks[t] = sp
    click()
  end
  ui.scripts.click = function(self)
    if game.g.gamepad and S.retrigger then return end -- A held down: not a new press
    if not game.g.gamepad and isShift() then return self.spt_x() end
    if carrying(obj) then
      S.carry = nil -- drop it back into the list
      click()
      return
    end
    local sp = spore()
    if sp == nil then return end
    S.carry = { obj = obj, sp = sp }
    click()
  end
  ui.scripts.draw = function(self)
    self.sprite_frame = (game.g.highlighted_ui == self) and 4 or 3
    local sx, sy = self:drawself()
    local sp = spore()
    if sp and tn.internals.sprites['sp_' .. sp .. '_item'] then
      tn.draw.sprite('sp_' .. sp .. '_item', 1, sx + 2, sy + 2)
    end
    focus(self, sx, sy, 20, 20)
  end
  ui.scripts.tooltip = function()
    local sp = spore()
    local pad = game.g.gamepad
    local c = carrying(obj)
    if c then return { title = sporeName(c.sp), desc = (pad and 'A' or 'Click') .. ': put it down.', key = 'ld' .. c.sp } end
    if sp == nil then
      return { title = 'Spore Tester', desc = #found() == 0 and 'Spores you find will show up here.' or 'No more spores match the filter.', key = 'le' }
    end
    -- (key: the game only rebuilds a tooltip when its key changes)
    local t = nextEmpty(obj)
    local desc = (pad and 'A' or 'Click') .. ': pick it up. ' .. (pad and 'X' or 'Shift click') .. ': '
      .. (t and ('put it in slot ' .. t .. '.') or 'all 6 slots are full.')
    return { title = sporeName(sp), desc = desc, mushrooms = { mushroomOf(sp) }, key = sp .. tostring(t) .. (pad and 'g' or 'm') }
  end
end

-- one of the 6 pair slots
local function makePairSlot(obj, p)
  local r = math.ceil(p / 2)
  local ui = tn.class.ui:new(PAIR_X[2 - p % 2], ROW_Y[r], 'sp_menu_slot', obj.menu, 'spt_pair')
  ui.spt_obj, ui.spt_pair = obj, p
  -- X / shift click: empty it
  ui.spt_x = function()
    if carrying(obj) or obj.props.picks[p] == '' then return end
    obj.props.picks[p] = ''
    click()
  end
  ui.scripts.click = function(self)
    if game.g.gamepad and S.retrigger then return end -- A held down: not a new press
    if not game.g.gamepad and isShift() then return self.spt_x() end
    local picks = obj.props.picks
    local c = carrying(obj)
    if c then
      -- put it here; whatever was here is now in your hand
      local old = picks[p]
      picks[p] = c.sp
      if old ~= '' then S.carry = { obj = obj, sp = old, from = p } else S.carry = nil end
      click()
    elseif picks[p] ~= '' then
      S.carry = { obj = obj, sp = picks[p], from = p }
      picks[p] = ''
      click()
    end
  end
  ui.scripts.draw = function(self)
    local sx, sy = self:drawself()
    local sp = obj.props.picks[p]
    if sp ~= '' and tn.internals.sprites['sp_' .. sp .. '_item'] then
      tn.draw.sprite('sp_' .. sp .. '_item', 1, sx + 2, sy + 2)
    end
    if nextEmpty(obj) == p then frame(sx, sy, 20, 20, { 250, 210, 70 }) end
    focus(self, sx, sy, 20, 20)
  end
  ui.scripts.tooltip = function()
    local sp = obj.props.picks[p]
    local pad = game.g.gamepad
    local c = carrying(obj)
    local key = 'p' .. p .. sp .. (c and ('c' .. c.sp) or '') .. (pad and 'g' or 'm')
    if c then
      return { title = sporeName(c.sp), desc = (pad and 'A: ' or 'Click: ') .. (sp == '' and 'put it here.' or 'swap them.')
        .. (pad and ' B' or ' Right click') .. ': put it back.', key = key }
    end
    if sp == '' then
      local desc = (nextEmpty(obj) == p) and 'The next spore goes here.' or 'Empty.'
      return { title = 'Empty slot', desc = desc, key = key }
    end
    local desc = (pad and 'A: pick it up. X: empty it.' or 'Click: pick it up. Shift click: empty it.')
    return { title = sporeName(sp), desc = desc, mushrooms = { mushroomOf(sp) }, key = key }
  end
end

-- the carried spore, drawn by the cursor
local function drawCarry()
  local c = S.carry
  if c == nil then return end
  local obj = c.obj
  if obj.destroyed or not obj.menu.is_open then putBack(); return end
  local spr = 'sp_' .. c.sp .. '_item'
  if not tn.internals.sprites[spr] then return end
  local x, y
  if game.g.gamepad then
    local hl = game.g.highlighted_ui
    if hl == nil or hl.spt_obj ~= obj then return end
    x = math.floor(hl.x - game.g.camera.draw_x) + 8
    y = math.floor(hl.y - game.g.camera.draw_y) - 8
  else
    x, y = math.floor(game.g.mouse.x) - 8, math.floor(game.g.mouse.y) - 8
  end
  tn.draw.sprite(spr, 1, x, y)
end

-------------------------------------------------------------------------------
-- while the tester is open the spore list sits where your inventory usually
-- is, so the inventory (and hotbar) are put away. The game's own close is
-- used, so on the Steam Deck your bag is copied back properly.
-------------------------------------------------------------------------------

local function hideInventory()
  local p = game.g.player
  if p == nil then return end
  S.hidden = S.hidden or {}
  if p.props.open then
    p:call('closeInventory')
    S.hidden.bag = true
  end
  if p.menu and p.menu.is_open then
    p.menu:close()
    S.hidden.bar = true
  end
end

local function restoreInventory()
  local h = S.hidden
  S.hidden = nil
  if h == nil or game.g.paused or game.g.game_state ~= 'GAME' then return end -- (unpausing reopens them)
  local p = game.g.player
  if h.bar and not p.menu.is_open then p.menu:open() end
end

local function placeList(obj)
  local lm = obj.spt_list
  if game.g.steamdeck then
    if not lm.is_relative then lm:relative(2, math.floor((game.g.game_height - LIST_H) / 2)) end
  else
    lm.is_relative = false
    local x = obj.menu.x - LIST_W - 15 -- (clear of the machine's side buttons)
    if x < tn.internals.view.draw_x + 2 then x = obj.menu.x + obj.menu.w + 4 end -- (no room on the left)
    if lm.x ~= x or lm.y ~= obj.menu.y then lm:move(x, obj.menu.y) end
  end
end

local function openTester(obj)
  if S.open == obj then return end
  if S.open then Tester.close(S.open) end
  S.open = obj
  Tester.refresh(obj)
  hideInventory()
  placeList(obj)
  obj.spt_list:open()
end

function Tester.close(obj)
  putBack()
  if obj.spt_list and obj.spt_list.is_open then obj.spt_list:close() end
  if S.open == obj then
    S.open = nil
    restoreInventory()
  end
end

-- the spore window's background: the inventory window's frame, but in its
-- darker style all the way (it has a lighter top part for the hotbar rows)
local PLAIN = { o = { 31, 38, 37 }, e = { 125, 96, 110 }, f = { 94, 75, 94 } }
local function plainRect(c, x, y, w, h)
  if w <= 0 or h <= 0 then return end
  love.graphics.setColor(PLAIN[c][1] / 255, PLAIN[c][2] / 255, PLAIN[c][3] / 255, 1)
  love.graphics.rectangle('fill', x, y, w, h)
end
local function drawPlainWindow(x, y, w, h)
  plainRect('o', x + 2, y + 1, w - 4, h - 2)  -- outline
  plainRect('o', x + 1, y + 2, w - 2, h - 4)
  plainRect('f', x + 2, y + 2, w - 4, h - 4)  -- fill
  plainRect('e', x + 3, y + 2, w - 6, 1)      -- light edge, with bevelled corners
  plainRect('e', x + 3, y + h - 3, w - 6, 1)
  plainRect('e', x + 2, y + 3, 1, h - 6)
  plainRect('e', x + w - 3, y + 3, 1, h - 6)
  plainRect('e', x + 3, y + 3, 1, 1)
  plainRect('e', x + w - 4, y + 3, 1, 1)
  plainRect('e', x + 3, y + h - 4, 1, 1)
  plainRect('e', x + w - 4, y + h - 4, 1, 1)
  love.graphics.setColor(1, 1, 1, 1)
end
local function plainMenuDraw(self)
  local mx = math.floor(self.x - tn.internals.view.draw_x)
  local my = math.floor(self.y - tn.internals.view.draw_y)
  drawPlainWindow(mx, my, self.w, self.h)
  self.scripts.draw(self, mx, my, true)
  for i = 1, #self.ui do self.ui[i]:draw() end
  self.scripts.draw(self, mx, my, false)
end

local function makeList(obj)
  local lm = tn.class.menu:new(0, 0, LIST_W, LIST_H, 'sp_menu17', true, false, 'tt_spt_list')
  lm.inst = obj
  lm.slots = {}
  lm.draw = plainMenuDraw
  obj.spt_list = lm
  for i = 1, LIST_COLS * LIST_ROWS do makeListSlot(obj, i) end
end

-- X / shift click on the list and the pairs; B / right click puts back
local function underCursor()
  local hl = game.g.highlighted_ui
  if hl and hl.spt_x and hl.spt_obj and not hl.spt_obj.destroyed and hl.spt_obj.menu.is_open then return hl end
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
    putBack()
    click()
    local hl = game.g.highlighted_ui
    game.g.highlighted_menu = { oid = 'picker', spt_fake = true, close = function() end,
      props = { parent = hl and hl.getMenu and hl:getMenu() or menu, target = hl } }
    return
  end
  local ui = underCursor()
  if ui and button == 'x' then ui.spt_x() end
end

local function onMouse(mtype, btn, phase)
  if phase ~= 'before' or mtype ~= 'pressed' or not isActive() or game.g.game_state ~= 'GAME' then return end
  if btn == 2 and S.carry then
    putBack() -- right click: put the spore back
    click()
    return
  end
  local ui = underCursor()
  if ui and btn == 2 then ui.spt_x() end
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
  local ui = tn.class.ui:new(RES_X, ROW_Y[r], 'sp_menu_slot', obj.menu, 'spt_result')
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
      -- arrow from the pair to what it prints
      local on = picks[r * 2 - 1] ~= '' or picks[r * 2] ~= ''
      tn.draw.sprite('sp_gui_progress_bg', on and 1 or 2, mx + ARROW_X, my + ROW_Y[r] + 5, 0, 13, 10)
      tn.draw.sprite('sp_ui_arrow1w', 1, mx + ARROW_X, my + ROW_Y[r] + 5)
    end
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
    obj:define({ picks = { '', '', '', '', '', '' }, filter = {}, list = {} })
    obj.skeys = { 'picks' }
    obj.menu.label = 'SPORE TESTER'
    -- a plain window, without the game's item strip at the bottom
    local plain = plainFrame('sp_menu4')
    if plain and obj.menu.slice then
      obj.menu.sprite_id = plain
      obj.menu:resize(obj.menu.w, obj.menu.h)
    end
    makeList(obj)
    for i, t in ipairs(TRAITS) do makeFilterButton(obj, 6 + (i - 1) * 13, 'trait', t) end
    for i, m in ipairs(MODES) do makeFilterButton(obj, 6 + 7 * 13 + 2 + (i - 1) * 13, 'mode', m) end
    for p = 1, 6 do makePairSlot(obj, p) end
    for r = 1, 3 do makeResult(obj, r) end
    makeClear(obj)
    makeMud(obj)
    obj.menu.scripts.draw = mdraw
    disguiseSave(obj)
    return obj
  end,
  -- the menu opened or closed: the spore list (with newly found spores)
  -- comes and goes with it
  change = function(self)
    if type(self.props.picks) ~= 'table' then self.props.picks = { '', '', '', '', '', '' } end
    for p = 1, 6 do
      if type(self.props.picks[p]) ~= 'string' then self.props.picks[p] = '' end
    end
    Tester.refresh(self)
    if self.menu.is_open then openTester(self) else Tester.close(self) end
  end,
  destroy = function(self)
    Tester.close(self)
    if self.spt_list then pcall(function() self.spt_list:destroy() end) end
    game.class.obj.destroy(self)
  end,
}

-------------------------------------------------------------------------------
-- gamepad: the game only lines up moves for buttons at the exact same x, so
-- in the tester (and its spore list) pick the nearest button in that direction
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
    local obj = cmenu.inst
    local uis = {}
    for _, u in ipairs(obj.menu.ui) do uis[#uis + 1] = u end
    if obj.spt_list and obj.spt_list.is_open then
      for _, u in ipairs(obj.spt_list.ui) do uis[#uis + 1] = u end
    end
    for _, u in ipairs(uis) do
      -- (from the list, skip the machine's side buttons: they're behind it)
      if u ~= cur and u.visible and u.bbox and not (cmenu ~= obj.menu and (u.rx or 0) < 0) then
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
    return orig(menu, direction, additional)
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
    if next(PLAIN) then plainFrame('sp_menu4') end -- (awake / dream colours)
    local ok, err = pcall(function()
      -- the stand-in picker B is given is only for that one press: if the
      -- game didn't use it (e.g. standing on a lilypad) don't leave it
      -- highlighted, or nothing else could be used
      local hm = game.g.highlighted_menu
      if hm and hm.spt_fake then
        game.g.highlighted_menu = hm.props.parent
        game.g.highlighted_ui = hm.props.target
      end
      local c = S.carry
      if c and (c.obj.destroyed or not c.obj.menu.is_open) then putBack() end
      local o = S.open
      if o then
        if o.destroyed or not o.menu.is_open then
          Tester.close(o)
        else
          hideInventory() -- (if the game opened it again)
          if not o.spt_list.is_open then o.spt_list:open() end
          placeList(o)
        end
      elseif S.hidden then
        restoreInventory()
      end
    end)
    if not ok then print('[Spore Tester] ' .. tostring(err)) end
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
