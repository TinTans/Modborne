-- Ribbit Search
-- Ribbit to call frogs to you, and choose which ones.
--  * Ribbit (right stick click on gamepad, space on keyboard): nearby wild
--    frogs that match your search hop towards you once or twice.
--  * Hold the ribbit button to open the search grid: one row per trait, 1 to 7
--    across. Select as many values as you like (e.g. Umbrage 5, 6, 7 and
--    Edacity 1, 2, 3). A frog must match every trait row you used, and any of
--    the values picked in that row.
--  * Select a trait letter to toggle its whole row. "Clear" removes every
--    selection, "All" selects everything. With nothing selected, all frogs come.
-- The search is remembered (mods/data/ribbit-search.json).

local TRAITS = { 'a', 'n', 'o', 'u', 'r', 'e', 's' }
local SAVE_FILE = 'ribbit-search.json'

local RIBBET_RANGE = 96 -- same range the game uses on gamepad
local HOP_LEN = 24      -- longest hop, matches the game's normal hops
local STOP_DIST = 14    -- frogs stop about this far from you
local HOLD_TIME = 0.45  -- seconds held to open the grid

-- grid layout
local CELL = 9
local STEP_X, STEP_Y = 10, 10
local GX, GY = 16, 15
local W = GX + 7 * STEP_X + 8
local BTN_W, BTN_H = 26, 12
local BTN_Y = GY + 7 * STEP_Y + 3
local H = BTN_Y + BTN_H + 5
local ON = { 120, 225, 95, 1 }

game.ribbit_search = game.ribbit_search or {}
local S = game.ribbit_search
S.sel = S.sel or {}
S.followers = S.followers or {}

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
-- search state
-------------------------------------------------------------------------------

local function isOn(t, v) return S.sel[t] ~= nil and S.sel[t][v] == true end

local function setOn(t, v, on)
  S.sel[t] = S.sel[t] or {}
  S.sel[t][v] = on or nil
  if next(S.sel[t]) == nil then S.sel[t] = nil end
end

local function anySelected() return next(S.sel) ~= nil end

local function saveSel()
  local out = {}
  for t, vals in pairs(S.sel) do
    out[t] = {}
    for v in pairs(vals) do table.insert(out[t], v) end
  end
  pcall(mod.save, out, SAVE_FILE)
end

local function loadSel()
  local ok, data = pcall(mod.load, SAVE_FILE)
  S.sel = {}
  if ok and type(data) == 'table' then
    for _, t in ipairs(TRAITS) do
      if type(data[t]) == 'table' then
        for _, v in ipairs(data[t]) do
          if type(v) == 'number' and v >= 1 and v <= 7 then setOn(t, v, true) end
        end
      end
    end
  end
end

local function matches(frog)
  if not anySelected() then return true end
  local traits = frog.props and frog.props.traits
  if type(traits) ~= 'table' then return false end
  for t, vals in pairs(S.sel) do
    if not vals[traits[t]] then return false end
  end
  return true
end

-------------------------------------------------------------------------------
-- calling frogs
-------------------------------------------------------------------------------

local function nearbyFrogs(range)
  local p = game.g.player
  local list = {}
  for i = 1, #tn.internals.activeobjs do
    local o = tn.internals.activeobjs[i]
    if o and o.oid == 'frog' and o.props and o.visible and not o.props.pet and not o.props.zen
      and not o.props.faker and not o.props.frozen and o.props.frogspot == 0
      and o.layer == p.layer
      and tn.util.distance(o.x + 8, o.y + 8, p.x + 8, p.y + 11) < range then
      list[#list + 1] = o
    end
  end
  return list
end

-- the game makes one random nearby frog hop over when you ribbit; while a
-- search is set, frogs that don't match are skipped for that one ribbit
local function hideNonMatching()
  if not isActive() or not anySelected() or game.g.player == nil then return end
  S.hidden = S.hidden or {}
  for _, o in ipairs(nearbyFrogs(RIBBET_RANGE)) do
    if not o.props.timeout and not matches(o) then
      o.props.timeout = true
      S.hidden[#S.hidden + 1] = o
    end
  end
end

local function unhide()
  if S.hidden == nil then return end
  for _, o in ipairs(S.hidden) do
    if o.props then o.props.timeout = false end
  end
  S.hidden = nil
end

local function callFrogs()
  for _, o in ipairs(nearbyFrogs(RIBBET_RANGE)) do
    if matches(o) then
      S.followers[o] = { hops = love.math.random(1, 2), wait = love.math.random(1, 4) / 10 }
    end
  end
end

local function stepFollowers(dt)
  local p = game.g.player
  for o, f in pairs(S.followers) do
    if o.destroyed or o.props == nil or o.props.pet or o.props.frozen or o.layer ~= p.layer then
      S.followers[o] = nil
    elseif not o.props.jumping then
      f.wait = f.wait - dt
      if f.wait <= 0 then
        local dx = (p.x + 8) - (o.x + 6)
        local dy = (p.y + 11) - (o.y + 6)
        local dist = math.sqrt(dx * dx + dy * dy)
        if dist <= STOP_DIST or f.hops <= 0 then
          S.followers[o] = nil
        else
          local len = math.min(HOP_LEN, dist - STOP_DIST) + love.math.random(-2, 2)
          local tx = o.x + (dx / dist) * len
          local ty = o.y + (dy / dist) * len
          local landing = game.collision.getTile(tx + 5, ty + 9, o.layer)
          if landing == 'deep' or landing == 'ocean' then
            S.followers[o] = nil -- don't follow you into deep water
          else
            o.props.pjump = true -- the frog makes its landing spot its new home
            o:call('hop', tx, ty)
            f.hops = f.hops - 1
            f.wait = love.math.random(3, 6) / 10
            if f.hops <= 0 then S.followers[o] = nil end
          end
        end
      end
    end
  end
end

-------------------------------------------------------------------------------
-- search grid (a pop-up using the game's 'picker' behaviour: the d-pad moves
-- around it, A selects, B closes)
-------------------------------------------------------------------------------

local function buildSprites()
  if tn.internals.sprites['sp_rsearch_cell'] then return true end
  local c = love.graphics.newCanvas(CELL * 2 + BTN_W * 2, BTN_H)
  c:setFilter('nearest', 'nearest')
  love.graphics.push('all')
  love.graphics.setCanvas(c)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setShader()
  local cell_fill = { { 0.13, 0.17, 0.20 }, { 0.27, 0.34, 0.38 } }
  local cell_edge = { { 0.20, 0.27, 0.30 }, { 0.85, 0.85, 0.80 } }
  for f = 1, 2 do
    local ox = (f - 1) * CELL
    love.graphics.setColor(cell_edge[f][1], cell_edge[f][2], cell_edge[f][3], 1)
    love.graphics.rectangle('fill', ox, 0, CELL, CELL)
    love.graphics.setColor(cell_fill[f][1], cell_fill[f][2], cell_fill[f][3], 1)
    love.graphics.rectangle('fill', ox + 1, 1, CELL - 2, CELL - 2)
  end
  local btn_fill = { { 0.20, 0.16, 0.13 }, { 0.36, 0.29, 0.22 } }
  for f = 1, 2 do
    local ox = CELL * 2 + (f - 1) * BTN_W
    love.graphics.setColor(0.10, 0.08, 0.06, 1)
    love.graphics.rectangle('fill', ox + 1, 0, BTN_W - 2, BTN_H)
    love.graphics.rectangle('fill', ox, 1, BTN_W, BTN_H - 2)
    love.graphics.setColor(btn_fill[f][1], btn_fill[f][2], btn_fill[f][3], 1)
    love.graphics.rectangle('fill', ox + 1, 1, BTN_W - 2, BTN_H - 2)
  end
  love.graphics.pop()
  tn.internals.textures['rsearch_tex'] = { id = 'rsearch_tex', image = c }
  tn.class.sprite:new('sp_rsearch_cell', 'rsearch_tex', 0, 0, CELL, CELL, 2)
  tn.class.sprite:new('sp_rsearch_btn', 'rsearch_tex', CELL * 2, 0, BTN_W, BTN_H, 2)
  return true
end

local function textW(label)
  local ok, w = pcall(function() return tn.internals.font_char_active:getWidth(label) - 1 end)
  if ok then return w end
  return #label * 5
end

local function traitName(t) return game.g.locale['label_trait_' .. t] or string.upper(t) end

local function closeGrid()
  local ed = S.grid
  if ed == nil or not ed.is_open then return end
  ed:close()
  if game.g.highlighted_menu == ed then
    game.g.highlighted_menu = nil
    game.g.highlighted_ui = nil
  end
end

local function makeCell(ed, t, v)
  local trait = TRAITS[t]
  local ui = tn.class.ui:new(GX + (v - 1) * STEP_X, GY + (t - 1) * STEP_Y, 'sp_rsearch_cell', ed, 'rsearch_cell')
  ui.scripts.click = function(self)
    setOn(trait, v, not isOn(trait, v))
    saveSel()
    game.g.audio:call('play', 'click')
  end
  ui.scripts.draw = function(self)
    local sx, sy = self:drawself()
    if isOn(trait, v) then
      tn.draw.color(game.g.colors['trait_' .. trait])
      love.graphics.rectangle('fill', sx + 2, sy + 2, CELL - 4, CELL - 4)
      tn.draw.color()
    end
  end
  ui.scripts.tooltip = function(self)
    return { title = traitName(trait) .. ' ' .. tostring(v), desc = isOn(trait, v) and 'Searching for this (select to remove)' or 'Select to search for this' }
  end
  return ui
end

-- the trait letter: toggles the whole row
local function makeRow(ed, t)
  local trait = TRAITS[t]
  local ui = tn.class.ui:new(4, GY + (t - 1) * STEP_Y, 'sp_rsearch_cell', ed, 'rsearch_row')
  ui.scripts.click = function(self)
    local full = true
    for v = 1, 7 do if not isOn(trait, v) then full = false end end
    for v = 1, 7 do setOn(trait, v, not full) end
    saveSel()
    game.g.audio:call('play', 'click')
  end
  ui.scripts.draw = function(self)
    local sx, sy = self:drawself()
    local acro = game.g.locale['label_trait_acro_' .. trait] or string.upper(trait)
    tn.draw.text(acro, sx + math.floor((CELL - textW(acro)) / 2), sy - 2, game.g.colors['trait_' .. trait])
  end
  ui.scripts.tooltip = function(self)
    return { title = traitName(trait), desc = 'Select to toggle the whole row' }
  end
  return ui
end

local function makeButton(ed, x, label, tip, onclick)
  local ui = tn.class.ui:new(x, BTN_Y, 'sp_rsearch_btn', ed, 'rsearch_button')
  ui.scripts.click = function(self)
    game.g.audio:call('play', 'click')
    onclick()
  end
  ui.scripts.draw = function(self)
    local sx, sy = self:drawself()
    tn.draw.text(label, sx + math.floor((BTN_W - textW(label)) / 2), sy - 1, { 255, 255, 255, 1 })
  end
  ui.scripts.tooltip = function(self) return { title = label, desc = tip } end
  return ui
end

local function buildGrid()
  if S.grid then return S.grid end
  if not buildSprites() then return nil end
  local ed = tn.class.menu:new(0, 0, W, H, 'sp_tooltip', true, false, 'picker')
  ed.priority = true
  ed.props.options = {}
  ed.props.cells = {}
  for t = 1, 7 do
    makeRow(ed, t)
    for v = 1, 7 do table.insert(ed.props.cells, makeCell(ed, t, v)) end
  end
  makeButton(ed, 5, 'Clear', 'Search for every frog', function() S.sel = {}; saveSel() end)
  makeButton(ed, 5 + BTN_W + 3, 'All', 'Select every value', function()
    for _, t in ipairs(TRAITS) do for v = 1, 7 do setOn(t, v, true) end end
    saveSel()
  end)
  ed.props.done = makeButton(ed, 5 + (BTN_W + 3) * 2, 'Done', 'Close', closeGrid)
  ed.scripts.draw = function(self, mx, my, before)
    if not before then return end
    for v = 1, 7 do
      local n = tostring(v)
      tn.draw.text(n, mx + GX + (v - 1) * STEP_X + math.floor((CELL - textW(n)) / 2), my + 1, { 200, 200, 190, 1 })
    end
    tn.draw.color(ON)
    if anySelected() then love.graphics.rectangle('fill', mx + 4, my + 5, 5, 5) end
    tn.draw.color()
  end
  S.grid = ed
  return ed
end

local function openGrid()
  local ed = buildGrid()
  if ed == nil then return end
  local cw = game.g.camera.w or game.g.game_width
  local ch = game.g.camera.h or game.g.game_height
  ed.depth = 1000
  ed:relative(math.floor((cw - W) / 2), math.floor((ch - H) / 2))
  ed:open()
  game.g.highlighted_menu = ed
  if game.g.gamepad == true then game.g.highlighted_ui = ed.props.cells[1] end
  game.g.audio:call('play', 'click')
end

-------------------------------------------------------------------------------
-- ribbit press / hold
-------------------------------------------------------------------------------

-- The ribbit button is learnt from whatever press made the frog ribbit, so
-- rebinding it (in the game, or with another mod) keeps the hold working.
-- Our input hooks run before the game handles a press, so the press that
-- started a ribbit is the last one recorded before the next step.
local function recordInput(kind, id)
  S.last_input = { kind = kind, id = id, step = S.steps or 0 }
  -- frogs that don't match must not answer this press if it turns out to be a ribbit
  local p = game.g.player
  if p and p.props.ribbet == false and p.props.hopping == false and p.props.onpad == nil
    and not (S.grid and S.grid.is_open) then
    pcall(hideNonMatching)
  end
end

local function pressFromInput()
  local li = S.last_input
  if li == nil or li.step ~= (S.steps or 0) then return { kind = 'unknown' } end
  -- keyboard: the game ribbits while its SPACE action is held (whatever key that is)
  if li.kind == 'key' and game.g.input and game.g.input:held('SPACE') then
    return { kind = 'action' }
  end
  return { kind = li.kind, id = li.id }
end

local function ribbitHeld()
  local pr = S.press
  if pr == nil then return false end
  if pr.kind == 'action' then
    return game.g.input ~= nil and game.g.input:held('SPACE')
  elseif pr.kind == 'pad' then
    return game.g.joystick ~= nil and game.g.joystick:isGamepadDown(pr.id)
  elseif pr.kind == 'key' then
    return love.keyboard.isDown(pr.id)
  elseif pr.kind == 'mouse' then
    return love.mouse.isDown(pr.id)
  end
  -- unknown source: fall back to the default buttons
  if game.g.joystick ~= nil and game.g.joystick:isGamepadDown('rightstick') then return true end
  return game.g.input ~= nil and game.g.input:held('SPACE')
end

-- keep the frog still while the grid is open (the game only freezes
-- the player for its own machine menus and the inventory)
local function freezePlayer(p, on)
  if on and S.froze == nil then
    S.froze = { prev = p.props.talking }
    p.props.talking = true
  elseif not on and S.froze ~= nil then
    p.props.talking = S.froze.prev
    S.froze = nil
  end
end

local function onStep(dt)
  unhide()
  local p = game.g.player
  if p == nil or game.g.game_state ~= 'GAME' or not isActive() then
    S.press = nil
    if p ~= nil then freezePlayer(p, false) end
    return
  end
  if S.grid and S.grid.is_open and game.g.highlighted_menu ~= S.grid and game.g.gamepad == true then
    closeGrid()
  end
  freezePlayer(p, S.grid ~= nil and S.grid.is_open == true)
  -- the game sets props.ribbet when you ribbit (keyboard or gamepad)
  local now = p.props.ribbet == true
  if now and not S.was_ribbet and not (S.grid and S.grid.is_open) then
    S.press = pressFromInput()
    S.press.t = 0
  end
  S.was_ribbet = now
  if S.press then
    S.press.t = S.press.t + dt
    if not ribbitHeld() then
      callFrogs()
      S.press = nil
    elseif S.press.t >= HOLD_TIME then
      S.press = nil
      pcall(openGrid)
    end
  end
  stepFollowers(dt)
end

return {

  load = function(mod_id)
    S.mod_id = mod_id
    loadSel()
    return true
  end,

  step = function(dt)
    local ok, err = pcall(onStep, dt)
    if not ok then S.err = tostring(err) end
    S.steps = (S.steps or 0) + 1
  end,

  gamepad = function(gtype, button)
    if gtype == 'pressed' and isActive() then recordInput('pad', button) end
  end,

  key = function(k, sc, rep)
    if not rep and isActive() then
      local ok = pcall(love.keyboard.isDown, k)
      if ok then recordInput('key', k) end
    end
  end,

  mouse = function(mtype, btn, phase)
    if phase == 'before' and mtype == 'pressed' and isActive() and type(btn) == 'number' then
      recordInput('mouse', btn)
    end
  end,

}
