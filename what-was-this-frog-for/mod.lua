-- What was this frog for?!
-- Mark a breeding goal on frogspawn, tadpoles or frogs so you remember what
-- you were aiming for.
--  * Select a frog / frogspawn / tadpoles slot and use the button that opens
--    bags (right stick click on gamepad, right click with a mouse) to open the
--    goal grid: one row per trait, 1 to 7 across.
--    Pick a value per row (rows can be left empty). Pick it again to unset.
--    B, Done or the right stick again closes it.
--  * The item's tooltip has a line showing which button sets a goal.
--  * Hovering the item shows its usual trait card, with the goals circled
--    in green. Items with a goal get a small green dot in their slot.
--  * Every frog that comes from it (frogspawn -> tadpoles -> frogs, and any
--    breeding after that) keeps the goal. "Clear" removes it, so children
--    of that frog won't get it any more.
--
-- The goal is stored as stats.goal = { a = 5, s = 7, ... } on the item, so it
-- is saved with the game. With the mod off it is simply ignored.

local TRAITS = { 'a', 'n', 'o', 'u', 'r', 'e', 's' }
local GOAL_ITEMS = { frog = true, frogspawn = true, tadpoles = true }
local GREEN = { 120, 225, 95, 1 }

-- editor layout
local CELL = 9           -- cell sprite size
local STEP_X = 10
local STEP_Y = 10
local BTN_W, BTN_H = 33, 12
local BTN_Y = 4          -- Clear / Done at the top: one press up from the first row
local GX, GY = 16, BTN_Y + BTN_H + 15 -- first cell (column numbers sit above it)
local W = GX + 7 * STEP_X + 4
local H = GY + 7 * STEP_Y + 4

game.what_was_this_frog_for = game.what_was_this_frog_for or {}
local S = game.what_was_this_frog_for
S.patched = S.patched or setmetatable({}, { __mode = 'k' })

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

local function hasGoal(stats)
  return type(stats) == 'table' and type(stats.goal) == 'table' and next(stats.goal) ~= nil
end

local function copyGoal(goal)
  if type(goal) ~= 'table' or next(goal) == nil then return nil end
  local g = {}
  for k, v in pairs(goal) do g[k] = v end
  return g
end

-------------------------------------------------------------------------------
-- sprites (made at runtime)
-------------------------------------------------------------------------------

local function buildSprites()
  if tn.internals.sprites['sp_wwai_cell'] then return true end
  local c = love.graphics.newCanvas(CELL * 2 + BTN_W * 2, BTN_H)
  c:setFilter('nearest', 'nearest')
  love.graphics.push('all')
  love.graphics.setCanvas(c)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setShader()
  -- cell: 1 normal, 2 highlighted
  local cell_fill = { { 0.13, 0.17, 0.20 }, { 0.27, 0.34, 0.38 } }
  local cell_edge = { { 0.20, 0.27, 0.30 }, { 0.85, 0.85, 0.80 } }
  for f = 1, 2 do
    local ox = (f - 1) * CELL
    love.graphics.setColor(cell_edge[f][1], cell_edge[f][2], cell_edge[f][3], 1)
    love.graphics.rectangle('fill', ox, 0, CELL, CELL)
    love.graphics.setColor(cell_fill[f][1], cell_fill[f][2], cell_fill[f][3], 1)
    love.graphics.rectangle('fill', ox + 1, 1, CELL - 2, CELL - 2)
  end
  -- button: 1 normal, 2 highlighted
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
  tn.internals.textures['wwai_tex'] = { id = 'wwai_tex', image = c }
  tn.class.sprite:new('sp_wwai_cell', 'wwai_tex', 0, 0, CELL, CELL, 2)
  tn.class.sprite:new('sp_wwai_btn', 'wwai_tex', CELL * 2, 0, BTN_W, BTN_H, 2)
  return true
end

-- a green "circle" (rounded box) of w x h at x, y
local function ring(x, y, w, h)
  tn.draw.color(GREEN)
  love.graphics.rectangle('fill', x + 1, y, w - 2, 1)
  love.graphics.rectangle('fill', x + 1, y + h - 1, w - 2, 1)
  love.graphics.rectangle('fill', x, y + 1, 1, h - 2)
  love.graphics.rectangle('fill', x + w - 1, y + 1, 1, h - 2)
  tn.draw.color()
end

local function textW(label)
  local ok, w = pcall(function() return tn.internals.font_char_active:getWidth(label) - 1 end)
  if ok then return w end
  return #label * 5
end

-------------------------------------------------------------------------------
-- goal editor (a small pop-up menu; uses the game's 'picker' behaviour so the
-- d-pad moves around it and B closes it)
-------------------------------------------------------------------------------

local function editorStats()
  local ed = S.editor
  if ed == nil or ed.props.slot == nil then return nil end
  local slot = ed.props.slot
  if not GOAL_ITEMS[slot.props.item] or type(slot.props.stats) ~= 'table' then return nil end
  return slot.props.stats
end

local function closeEditor()
  local ed = S.editor
  if ed == nil or not ed.is_open then return end
  ed:close()
  if game.g.highlighted_menu == ed then
    game.g.highlighted_menu = ed.props.parent
    game.g.highlighted_ui = ed.props.target
  end
end

local function makeCell(ed, t, v)
  local trait = TRAITS[t]
  local ui = tn.class.ui:new(GX + (v - 1) * STEP_X, GY + (t - 1) * STEP_Y, 'sp_wwai_cell', ed, 'wwai_cell')
  ui.scripts.click = function(self)
    local stats = editorStats()
    if stats == nil then closeEditor(); return end
    local goal = stats.goal
    if type(goal) ~= 'table' then goal = {} end
    if goal[trait] == v then goal[trait] = nil else goal[trait] = v end
    if next(goal) == nil then stats.goal = nil else stats.goal = goal end
    game.g.audio:call('play', 'click')
  end
  ui.scripts.draw = function(self, sx, sy)
    local sx2, sy2 = self:drawself()
    local stats = editorStats()
    if stats == nil then return end
    if stats[trait] == v then
      tn.draw.color(game.g.colors['trait_' .. trait])
      love.graphics.rectangle('fill', sx2 + 2, sy2 + 2, CELL - 4, CELL - 4)
      tn.draw.color()
    end
    if type(stats.goal) == 'table' and stats.goal[trait] == v then
      ring(sx2 - 1, sy2 - 1, CELL + 2, CELL + 2)
      ring(sx2, sy2, CELL, CELL)
    end
  end
  ui.scripts.tooltip = function(self)
    local name = game.g.locale['label_trait_' .. trait] or trait
    local stats = editorStats()
    local now = stats and stats[trait]
    local desc = 'Set goal: ' .. tostring(v)
    if stats and type(stats.goal) == 'table' and stats.goal[trait] == v then desc = 'Goal: ' .. tostring(v) .. ' (select again to unset)' end
    if now then desc = desc .. '\nNow: ' .. tostring(now) end
    return { title = name, desc = desc }
  end
  return ui
end

local function makeButton(ed, x, label, tip, onclick)
  local ui = tn.class.ui:new(x, BTN_Y, 'sp_wwai_btn', ed, 'wwai_button')
  ui.scripts.click = function(self)
    game.g.audio:call('play', 'click')
    onclick()
  end
  ui.scripts.draw = function(self, sx, sy)
    local sx2, sy2 = self:drawself()
    tn.draw.text(label, sx2 + math.floor((BTN_W - textW(label)) / 2), sy2 - 1, { 255, 255, 255, 1 })
  end
  ui.scripts.tooltip = function(self)
    return { title = label, desc = tip }
  end
  return ui
end

local function buildEditor()
  if S.editor then return S.editor end
  if not buildSprites() then return nil end
  local ed = tn.class.menu:new(0, 0, W, H, 'sp_tooltip', true, false, 'picker')
  ed.priority = true
  ed.props.options = {}
  ed.props.cells = {}
  for t = 1, 7 do
    for v = 1, 7 do
      table.insert(ed.props.cells, makeCell(ed, t, v))
    end
  end
  ed.props.clear = makeButton(ed, 5, 'Clear', 'Remove the goal from this one', function()
    local stats = editorStats()
    if stats then stats.goal = nil end
  end)
  ed.props.done = makeButton(ed, W - BTN_W - 5, 'Done', 'Close', closeEditor)
  ed.scripts.draw = function(self, mx, my, before)
    if not before then return end
    -- column numbers and trait letters
    for v = 1, 7 do
      local n = tostring(v)
      tn.draw.text(n, mx + GX + (v - 1) * STEP_X + math.floor((CELL - textW(n)) / 2), my + GY - 14, { 200, 200, 190, 1 })
    end
    for t = 1, 7 do
      local trait = TRAITS[t]
      local acro = game.g.locale['label_trait_acro_' .. trait] or string.upper(trait)
      tn.draw.text(acro, mx + 5, my + GY + (t - 1) * STEP_Y - 2, game.g.colors['trait_' .. trait])
    end
  end
  S.editor = ed
  return ed
end

local function canEdit(slot)
  return slot ~= nil and slot.type == 'slot' and GOAL_ITEMS[slot.props.item]
    and type(slot.props.stats) == 'table'
    and (game.g.hand == nil or game.g.hand.props.item == '')
end

local function openEditor(slot)
  local ed = buildEditor()
  if ed == nil then return end
  if ed.is_open then ed:close() end
  local menu = slot:getMenu()
  ed.props.slot = slot
  ed.props.parent = menu
  ed.props.target = slot
  -- place it next to the slot, kept on screen
  local vx, vy = tn.internals.view.draw_x, tn.internals.view.draw_y
  local cw, ch = game.g.camera.w or game.g.game_width, game.g.camera.h or game.g.game_height
  local rx = slot.x - vx + 22
  if rx + W > cw - 2 then rx = slot.x - vx - W - 2 end
  local ry = slot.y - vy - math.floor(H / 2) + 10
  if ry + H > ch - 2 then ry = ch - H - 2 end
  if ry < 2 then ry = 2 end
  if rx < 2 then rx = 2 end
  ed.depth = (menu and menu.depth or 0) + 10
  ed:relative(rx, ry)
  ed:open()
  -- start the cursor on the current goal (or value) of the first trait
  local stats = slot.props.stats
  local start = 1
  if hasGoal(stats) and stats.goal.a then start = stats.goal.a
  elseif type(stats.a) == 'number' then start = math.max(1, math.min(7, stats.a)) end
  game.g.highlighted_menu = ed
  if game.g.gamepad == true then
    game.g.highlighted_ui = ed.props.cells[start]
  end
  game.g.audio:call('play', 'click')
end

local function tryOpen(slot)
  if not isActive() or game.g.game_state ~= 'GAME' then return false end
  if canEdit(slot) then
    local ok, err = pcall(openEditor, slot)
    if not ok then print('[what-was-this-frog-for] ' .. tostring(err)) end
    return ok
  end
  return false
end

-- mouse: right click on a slot is how bags open. For a frog item the game is
-- told it's a "bag" for that one click, and openBindex (which opens bags) is
-- caught to open the goal grid instead.
local function mouseBefore(mtype, btn)
  if mtype ~= 'pressed' or btn ~= 2 or not isActive() or game.g.game_state ~= 'GAME' then return end
  local slot = game.g.highlighted_ui
  if not canEdit(slot) then return end
  local def = game.g.dictionary[slot.props.item]
  if def == nil or def.pocket then return end
  def.pocket = true
  S.fake_pocket = def
end

local function mouseAfter()
  if S.fake_pocket then
    S.fake_pocket.pocket = nil
    S.fake_pocket = nil
  end
end

local function patchBindex()
  if game.ui == nil or game.ui.openBindex == nil or game.ui.wwai_bindex then return end
  local orig = game.ui.openBindex
  game.ui.openBindex = function(slot, ...)
    if S.fake_pocket and slot and GOAL_ITEMS[slot.props.item] then
      mouseAfter()
      tryOpen(slot)
      return
    end
    return orig(slot, ...)
  end
  game.ui.wwai_bindex = true
end

-- right stick: opened on the next step, so the game handles this press on the
-- slot itself (where it does nothing for frogs) instead of making you ribbit.
-- Pressed again while open, it closes the grid and goes back to the slot.
local function onToggle()
  if not isActive() or game.g.game_state ~= 'GAME' then return end
  if S.editor and S.editor.is_open then
    closeEditor()
  elseif canEdit(game.g.highlighted_ui) then
    S.pending = game.g.highlighted_ui
  end
end

-- close when the item or its menu goes away
local function stepEditor()
  mouseAfter()
  if S.pending then
    local slot = S.pending
    S.pending = nil
    if game.g.highlighted_ui == slot then tryOpen(slot) end
  end
  local ed = S.editor
  if ed == nil or not ed.is_open then return end
  local slot = ed.props.slot
  local menu = ed.props.parent
  if not isActive() or game.g.game_state ~= 'GAME' or editorStats() == nil
  or (menu and menu.is_open == false) then
    closeEditor()
  end
end

-------------------------------------------------------------------------------
-- green circles on the game's trait card (same maths as the game's draw)
-------------------------------------------------------------------------------

local function drawCardGoals()
  local traits = game.g.tooltip_traits
  if not hasGoal(traits) then return end
  if not (game.g.game_state == 'GAME' and game.g.tooltip and game.g.tooltip.visible) then return end
  if game.g.player == nil or game.g.player.props.disco ~= nil or game.g.cutscene or game.g.dev_photo_mode then return end
  if game.g.steamdeck and game.g.highlighted_obj and game.g.highlighted_obj.oid == 'frog' and game.g.highlighted_obj.props.pet then return end
  local tw, th = game.g.tooltip:dimensions()
  local ty = game.g.camera.h - th - 8
  local cx = math.floor(game.g.camera.w - 70)
  local cy = math.floor(ty - 79)
  local exp = game.g.language == 'cn' or game.g.language == 'jp'
  if exp then cy = cy - 14 end
  local rx = cx + 13
  local ry = cy + 5
  if game.g.language == 'cn' then ry = ry + 1 end
  for t = 1, #game.g.traits do
    local key = game.g.traits[t]
    local trait = traits[key]
    if trait and trait > 0 then
      local g = traits.goal[key]
      if g then
        ring(rx + (g - 1) * 6 - 1, ry - 1, 7, 9)
      end
      ry = ry + 10 + (exp and 2 or 0)
    end
  end
end

-------------------------------------------------------------------------------
-- green dot on slots holding an item with a goal
-------------------------------------------------------------------------------

local function patchDrawItem()
  if game.ui == nil or game.ui.drawItem == nil or game.ui.wwai_patched then return end
  local orig = game.ui.drawItem
  game.ui.drawItem = function(s, sx, sy, stype, ...)
    orig(s, sx, sy, stype, ...)
    if stype == 'slot' and isActive() and s and s.props and GOAL_ITEMS[s.props.item] and hasGoal(s.props.stats) then
      tn.draw.color(0, 0, 0, 1)
      love.graphics.rectangle('fill', sx + 14, sy + 1, 5, 5)
      tn.draw.color(GREEN)
      love.graphics.rectangle('fill', sx + 15, sy + 2, 3, 3)
      tn.draw.color()
    end
  end
  game.ui.wwai_patched = true
end

-------------------------------------------------------------------------------
-- passing the goal on
-------------------------------------------------------------------------------

local function sameTraits(a, b)
  if type(a) ~= 'table' or type(b) ~= 'table' then return false end
  if a.species ~= b.species then return false end
  for _, t in ipairs(TRAITS) do
    if a[t] ~= b[t] then return false end
  end
  return true
end

-- breeding: frogspawn (and tadpoles from the breeder) get the goal of the
-- parent they took after; if only one parent has a goal they get that one
local function patchGenetics()
  if game.genetics == nil or game.genetics.createSpawn == nil or game.genetics.wwai_patched then return end
  local orig = game.genetics.createSpawn
  game.genetics.createSpawn = function(frog1, frog2, ...)
    local spawn = orig(frog1, frog2, ...)
    if isActive() and type(spawn) == 'table' then
      local g1 = hasGoal(frog1) and frog1.goal or nil
      local g2 = hasGoal(frog2) and frog2.goal or nil
      local goal = nil
      if g1 and g2 then
        goal = sameTraits(spawn, frog2) and not sameTraits(spawn, frog1) and g2 or g1
      else
        goal = g1 or g2
      end
      spawn.goal = copyGoal(goal)
    end
    return spawn
  end
  game.genetics.wwai_patched = true
end

-- feeder: the frogs it hatches get the goal of the tadpoles
local function patchFeeder(obj)
  if obj == nil or S.patched[obj] or obj.alarm_scripts == nil or obj.alarm_scripts[100] == nil then return end
  local orig = obj.alarm_scripts[100]
  obj.alarm_scripts[100] = function(self, ...)
    local goal = isActive() and self.props.stats and copyGoal(self.props.stats.goal) or nil
    if goal == nil then return orig(self, ...) end
    local frog_cls = game.class.frog
    local orig_new = frog_cls.new
    local made = {}
    frog_cls.new = function(...)
      local f = orig_new(...)
      table.insert(made, f)
      return f
    end
    local ok, err = pcall(orig, self, ...)
    frog_cls.new = orig_new
    for _, f in ipairs(made) do
      if f and f.props and type(f.props.traits) == 'table' then
        f.props.traits.goal = copyGoal(goal)
      end
    end
    if not ok then error(err, 0) end
  end
  S.patched[obj] = true
end

local function patchFeederClass()
  local cls = game.class.feeder
  if cls == nil or cls.wwai_patched then return end
  local orig_new = cls.new
  cls.new = function(self, ...)
    local obj = orig_new(self, ...)
    pcall(patchFeeder, obj)
    return obj
  end
  cls.wwai_patched = true
end

local function patchExisting()
  local objs = tn.internals.activeobjs
  if objs == nil then return end
  for i = 1, #objs do
    local o = objs[i]
    if o and o.oid == 'feeder' and not S.patched[o] then pcall(patchFeeder, o) end
  end
end

-------------------------------------------------------------------------------
-- tooltip hint on frog / frogspawn / tadpoles slots: which button opens goals
-------------------------------------------------------------------------------

local function patchTooltipHint()
  local tt = game.g.tooltip
  if tt == nil or tt.set == nil or tt.wwai_hint then return end
  local orig = tt.set
  tt.set = function(self, lines, ...)
    local ui = game.g.highlighted_ui
    if isActive() and type(lines) == 'table' and ui and ui.type == 'slot' and ui.props
    and GOAL_ITEMS[ui.props.item] and ui.props.type ~= 'trash' and ui.props.type ~= 'pet' then
      local key = game.g.gamepad and '<sp_gp_rstick>' or '<sp_key_mouseright>'
      table.insert(lines, { text = key .. ' Set a breeding goal', color = game.g.colors.font_lbgrey })
    end
    return orig(self, lines, ...)
  end
  tt.wwai_hint = true
end

local function patchAll()
  pcall(patchGenetics)
  pcall(patchFeederClass)
  pcall(patchDrawItem)
  pcall(patchBindex)
  pcall(patchTooltipHint)
end

return {

  load = function(mod_id)
    S.mod_id = mod_id
    patchAll()
    return true
  end,

  start = function()
    patchAll()
    patchExisting()
  end,

  tock = function()
    patchAll()
    patchExisting()
  end,

  step = function(dt)
    stepEditor()
  end,

  draw = function(dtype)
    if dtype == 'ui' and isActive() then
      local ok, err = pcall(drawCardGoals)
      if not ok then S.draw_err = tostring(err) end
    end
  end,

  gamepad = function(gtype, button)
    if gtype == 'pressed' and button == 'rightstick' then onToggle() end
  end,

  mouse = function(mtype, btn, phase)
    if phase == 'before' then mouseBefore(mtype, btn) else mouseAfter() end
  end,

}
