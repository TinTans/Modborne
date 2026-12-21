-- Alchemist Filter
-- Adds a filter bar above the Alchemist's powder picker.
--  * Pick a trait (A N O U R E S) and/or an effect type (+, -, x).
--  * The picker then lists every stored powder that matches, plain and hybrid,
--    in one list - no more guessing which parent mushroom a hybrid is filed under.
--  * Click a highlighted filter again to switch it off. With no filter the
--    picker works exactly like before.
--
-- Effect types: + is "+1" (and "set to max"), - is "-1" (and "set to min"),
-- x is everything else (multipliers and other special effects).

local TRAITS = { 'a', 'n', 'o', 'u', 'r', 'e', 's' }
local MODES = { '+', '-', 'x' }
local PER_PAGE = 24
local BTN = 12          -- filter button size
local BASE_H = 97       -- the game's picker art is 146x97
local TOP = BTN + 3     -- the filter bar sits above it; the art and options move down by this
local BAR_Y = 2         -- filter buttons, inside the bar
local PAGE_Y = TOP + BASE_H + 1 -- page arrows, in a strip under the art (only with 2+ pages)

game.alchemist_filter = game.alchemist_filter or {}
local S = game.alchemist_filter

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

local function modeOf(buff_mod)
  if buff_mod == '➕1' or buff_mod == 'MAX' then return '+' end
  if buff_mod == '➖1' or buff_mod == 'MIN' then return '-' end
  return 'x'
end

-- the combined effect of a powder (one or two mushrooms) on each trait,
-- worked out in the same order as the game: +/- first, then multipliers,
-- then MAX/MIN, then suppress. Returns trait -> '+', '-' or 'x'.
-- Effects that cancel out (+1 and -1) give no entry at all.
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

local function powderMatches(powder, trait, mode)
  local oids = { powder.mushroom }
  if powder.blend ~= nil and powder.blend ~= '' then table.insert(oids, powder.blend) end
  local net = netEffects(oids)
  for t, m in pairs(net) do
    local t_ok = trait == nil or t == ('trait_' .. trait)
    local m_ok = mode == nil or m == mode
    if t_ok and m_ok then return true end
  end
  return false
end

-- effect lines for a tooltip, same wording as the game's own tooltips
local function effectLines(oid, extras)
  local def = game.g.dictionary[oid]
  if def == nil or def.buff == nil then return end
  local L = game.g.locale
  for m = 1, #def.buff do
    local trait = def.buff_col[m]
    local label = L['label_' .. trait] or trait
    local buff = def.buff[m]
    local num = tn.util.ternary(def.buff_mod[m] == '*2', '2', '1')
    buff = buff:gsub('{{NUM}}', num):gsub('{{TRAIT}}', label)
    if buff:find('MAX') and L['label_modifier_max_sh'] then buff = L['label_modifier_max_sh']:gsub('{{TRAIT}}', label) end
    if buff:find('MIN') and L['label_modifier_min_sh'] then buff = L['label_modifier_min_sh']:gsub('{{TRAIT}}', label) end
    if buff:find('SUPRESS') and L['label_modifier_supress_sh'] then buff = L['label_modifier_supress_sh']:gsub('{{TRAIT}}', label) end
    table.insert(extras, { text = buff, color = game.g.colors[trait] })
  end
end

-------------------------------------------------------------------------------
-- button sprite (made at runtime): 4 frames of 12x12
--   1 normal, 2 hover, 3 selected, 4 selected + hover
-------------------------------------------------------------------------------

-- small status file (mods/data/alchemist-filter-debug.json) to help fix problems
local function debugNote(key, value)
  S.debug = S.debug or {}
  S.debug[key] = value
  pcall(mod.save, S.debug, 'alchemist-filter-debug.json')
end

local BTN_SPRITE = 'sp_mushroom_filter_btn'

local function buildSprite()
  if tn.internals.sprites['sp_mushroom_filter_btn'] then return true end
  local c = love.graphics.newCanvas(BTN * 4, BTN)
  c:setFilter('nearest', 'nearest')
  love.graphics.push('all')
  love.graphics.setCanvas(c)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setShader()
  local fills = {
    { 0.20, 0.16, 0.13 }, { 0.30, 0.24, 0.19 },
    { 0.85, 0.72, 0.38 }, { 0.95, 0.84, 0.50 },
  }
  for f = 1, 4 do
    local ox = (f - 1) * BTN
    love.graphics.setColor(0.10, 0.08, 0.06, 1)
    love.graphics.rectangle('fill', ox + 1, 0, BTN - 2, BTN)
    love.graphics.rectangle('fill', ox, 1, BTN, BTN - 2)
    love.graphics.setColor(fills[f][1], fills[f][2], fills[f][3], 1)
    love.graphics.rectangle('fill', ox + 1, 1, BTN - 2, BTN - 2)
  end
  love.graphics.pop()
  tn.internals.textures['mushroom_filter_tex'] = { id = 'mushroom_filter_tex', image = c }
  tn.class.sprite:new('sp_mushroom_filter_btn', 'mushroom_filter_tex', 0, 0, BTN, BTN, 4)
  return true
end

-------------------------------------------------------------------------------
-- picker patch
-------------------------------------------------------------------------------

local function ensureSprite()
  local ok, err = pcall(buildSprite)
  if ok and tn.internals.sprites['sp_mushroom_filter_btn'] then
    BTN_SPRITE = 'sp_mushroom_filter_btn'
    debugNote('sprite', 'ok')
  else
    BTN_SPRITE = 'sp_gui_feeder_bicon_bg' -- fallback: a small box from the game
    debugNote('sprite', 'fallback: ' .. tostring(err))
  end
end

local function filterOn(picker)
  local f = picker.props.mf
  return isActive() and f ~= nil and (f.trait ~= nil or f.mode ~= nil)
end

-- reopen the list, but keep the gamepad cursor on the button just pressed
local function reopen(picker, btn)
  picker:call('open')
  if game.g.gamepad == true and btn ~= nil then
    game.g.highlighted_menu = picker
    game.g.highlighted_ui = btn
  end
end

local function refresh(picker, btn)
  picker.props.mf.page = 1
  reopen(picker, btn)
end

-- ink rows (top, height) of the game font's glyphs, used to centre labels
local INK = { ['+'] = { 6, 3 }, ['-'] = { 7, 1 }, x = { 5, 5 }, ['«'] = { 4, 5 }, ['»'] = { 4, 5 } }

local function makeButton(picker, x, y, kind, value)
  local ui = tn.class.ui:new(x, y, BTN_SPRITE, picker, 'mushroom_filter')
  ui.props.kind = kind
  ui.props.value = value
  ui.scripts.click = function(self)
    local f = picker.props.mf
    if kind == 'trait' then
      f.trait = tn.util.ternary(f.trait == value, nil, value)
    elseif kind == 'mode' then
      f.mode = tn.util.ternary(f.mode == value, nil, value)
    elseif kind == 'page' then
      local pages = math.max(1, math.ceil(#f.results / PER_PAGE))
      f.page = ((f.page - 1 + value) % pages) + 1
      reopen(picker, self)
      return
    end
    game.g.audio:call('play', 'click')
    refresh(picker, self)
  end
  ui.scripts.draw = function(self, sx, sy)
    local f = picker.props.mf
    local on = (kind == 'trait' and f.trait == value) or (kind == 'mode' and f.mode == value)
    self.sprite_frame = tn.util.ternary(on, 3, 1)
    if BTN_SPRITE ~= 'sp_mushroom_filter_btn' then self.sprite_frame = 1 end
    self:drawself()
    local label, color
    if kind == 'trait' then
      local name = game.g.locale['label_trait_' .. value] or value
      label = string.upper(name:sub(1, 1))
      color = game.g.colors['trait_' .. value]
    elseif kind == 'mode' then
      label = value
      color = { 255, 255, 255, 1 }
    else
      label = tn.util.ternary(value < 0, '«', '»')
      color = { 255, 255, 255, 1 }
    end
    if on then color = { 40, 25, 12, 1 } end
    local font = tn.internals.font_char_active
    local ok, w = pcall(function() return font:getWidth(label) - 1 end)
    if not ok then w = 5 end
    local ink = INK[label] or { 3, 7 }
    local tx = sx + math.floor((BTN - w) / 2)
    local ty = sy + math.floor((BTN - ink[2]) / 2) - ink[1]
    tn.draw.text(label, tx, ty, color)
  end
  ui.scripts.tooltip = function(self)
    if kind == 'trait' then
      return { title = 'Filter by trait', desc = game.g.locale['label_trait_' .. value] or value }
    elseif kind == 'mode' then
      local names = { ['+'] = 'Increases the trait', ['-'] = 'Decreases the trait', ['x'] = 'Multiplies or other special effect' }
      return { title = 'Filter by effect', desc = names[value] }
    end
    return { title = tn.util.ternary(value < 0, 'Previous page', 'Next page'), desc = '' }
  end
  return ui
end

-- the picker art with room for the filter bar on top (2 frames, like a menu)
local function pickerSprite()
  if tn.internals.sprites['sp_mf_picker'] then return true end
  local art = tn.internals.sprites['sp_predictor_selection']
  if not (art and art.frames and art.frames[1]) then return false end
  local h = TOP + BASE_H
  local canvas = love.graphics.newCanvas(146 * 2, h)
  canvas:setFilter('nearest', 'nearest')
  love.graphics.push('all')
  love.graphics.setCanvas(canvas)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setShader()
  love.graphics.setColor(1, 1, 1, 1)
  for f = 1, 2 do
    love.graphics.draw(art.texture, art.frames[math.min(f, #art.frames)], (f - 1) * 146, TOP)
  end
  love.graphics.pop()
  tn.internals.textures['mf_picker_tex'] = { id = 'mf_picker_tex', image = canvas }
  tn.class.sprite:new('sp_mf_picker', 'mf_picker_tex', 0, 0, 146, h, 2)
  return true
end

local function patchPicker(picker, alchemist)
  if picker == nil or picker.props.mf then return end
  if not pickerSprite() then return end
  picker.sprite_id = 'sp_mf_picker'
  for o = 1, #picker.props.options do
    local option = picker.props.options[o]
    option:reposition(option.ox, option.oy + TOP)
  end
  picker.props.mf = { trait = nil, mode = nil, page = 1, results = {} }
  S.patched = (S.patched or 0) + 1
  debugNote('pickers_patched', S.patched)
  local f = picker.props.mf

  -- filter bar: traits on the left, effect types on the right
  local x = 5
  for t = 1, #TRAITS do
    makeButton(picker, x, BAR_Y, 'trait', TRAITS[t])
    x = x + BTN + 1
  end
  x = x + 5
  for m = 1, #MODES do
    makeButton(picker, x, BAR_Y, 'mode', MODES[m])
    x = x + BTN + 1
  end
  -- page arrows (only shown when there are more than 24 results)
  f.prev = makeButton(picker, 5, PAGE_Y, 'page', -1)
  f.next = makeButton(picker, 146 - 5 - BTN, PAGE_Y, 'page', 1)
  picker:resize(picker.w, TOP + BASE_H)

  picker.scripts.draw = function(menu, mx, my, bg)
    if bg == true then
      -- the bar's panel covers the art's top edge; the page strip its bottom edge
      tn.draw.slice('sp_tooltip', 1, mx, my, 146 - 4, TOP - 3)
      if f.prev.visible then
        tn.draw.slice('sp_tooltip', 1, mx, my + PAGE_Y - 2, 146 - 4, TOP - 3)
      end
    elseif f.prev.visible then
      local pages = math.max(1, math.ceil(#f.results / PER_PAGE))
      tn.draw.text(tostring(f.page) .. ' / ' .. tostring(pages), mx, my + PAGE_Y + 1, { 255, 255, 255, 1 }, nil, 146, 'center')
    end
  end

  local orig_open = picker.scripts.open
  picker.scripts.open = function(self)
    -- the game puts the picker where its art (and the little pointer on its
    -- left edge) lines up with the slot: move it up by the bar's height, once
    if self.x ~= f.at_x or self.y ~= f.at_y then
      self:move(self.x, self.y - TOP)
      f.at_x, f.at_y = self.x, self.y
    end
    if not filterOn(self) then
      f.prev.visible = false
      f.next.visible = false
      self:resize(self.w, TOP + BASE_H)
      for o = 1, #self.props.options do self.props.options[o].props.mf = false end
      return orig_open(self)
    end
    -- every stored powder (plain + hybrid) that matches the filter
    f.results = {}
    local list = alchemist.props.powder_list or {}
    for p = 1, #list do
      local powder = list[p]
      if powder.mushroom ~= '' and not powder.mushroom:find('h_mushroom') and powderMatches(powder, f.trait, f.mode) then
        table.insert(f.results, powder)
      end
    end
    local pages = math.max(1, math.ceil(#f.results / PER_PAGE))
    if f.page > pages then f.page = 1 end
    local many = pages > 1
    f.prev.visible = many
    f.next.visible = many
    self:resize(self.w, tn.util.ternary(many, PAGE_Y + BTN + 2, TOP + BASE_H))
    local start = (f.page - 1) * PER_PAGE
    for o = 1, #self.props.options do
      local option = self.props.options[o]
      local powder = f.results[start + o]
      if o <= PER_PAGE and powder then
        option:define({
          icon = powder.mushroom,
          hybrid = powder.blend,
          value = powder.oid,
          count = powder.count,
          mushroom = powder.mushroom,
          discovered = 1,
          bonus = ''
        })
        option.props.mf = true
      else
        option:define({ icon = '', value = '', count = 0, hybrid = '', mushroom = '' })
        option.props.mf = false
      end
    end
    if game.g.gamepad == true then
      game.g.highlighted_menu = self
      game.g.highlighted_ui = self.props.options[1]
    end
  end

  -- picking from a filtered list sets the powder (plain or hybrid) directly
  local orig_pick = picker.scripts.pick
  picker.scripts.pick = function(self, value)
    if not filterOn(self) then
      local r = orig_pick(self, value)
      -- the game opens the hybrid picker at this picker's position; its art
      -- has no bar on top, so move it back down to line up with the slot
      local p2 = alchemist.menu and alchemist.menu.picker2
      if p2 and p2.is_open and p2.x == self.x and p2.y == self.y then
        p2:move(self.x, self.y + TOP)
      end
      return r
    end
    local target = self.props.target
    if target == nil or target == -1 then return end
    if value ~= '' and value:find('hmushroom') then
      local data = tn.util.split(value, '([^_]+)')
      target.props.option = data[1]:gsub('hmushroom', 'mushroom')
      target.props.hybrid = data[2]
    else
      target.props.option = value
      target.props.hybrid = ''
    end
    target:call('pick')
    self.props.target = -1
    self:close()
  end

  -- tooltips for filtered results list the combined effects
  for o = 1, #picker.props.options do
    local option = picker.props.options[o]
    local orig_tip = option.scripts.tooltip
    option.scripts.tooltip = function(button)
      if not button.props.mf or button.props.value == '' then return orig_tip(button) end
      local L = game.g.locale
      local title = L[button.props.mushroom .. '_name'] or button.props.mushroom
      local extras = {}
      effectLines(button.props.mushroom, extras)
      if button.props.hybrid ~= '' then
        local second = L[button.props.hybrid .. '_name'] or button.props.hybrid
        title = title .. ' + ' .. second
        effectLines(button.props.hybrid, extras)
      end
      return { title = title, desc = 'x' .. tostring(button.props.count), extra = extras }
    end
  end
end

local function patchAlchemistClass()
  local cls = game.class.alchemist
  if cls == nil or cls.mushroom_filter then return end
  local orig_new = cls.new
  cls.new = function(self, ...)
    local obj = orig_new(self, ...)
    if obj and obj.menu and obj.menu.picker1 then
      local ok, err = pcall(patchPicker, obj.menu.picker1, obj)
      if not ok then debugNote('patch_error', tostring(err)) end
    end
    return obj
  end
  cls.mushroom_filter = true
  debugNote('class_patched', true)
end

-- also catch alchemists that already exist (e.g. mod switched on mid-game)
local function patchExisting()
  local objs = tn.internals.activeobjs
  if objs == nil then return end
  for i = 1, #objs do
    local o = objs[i]
    if o and o.oid == 'alchemist' and o.menu and o.menu.picker1 and not o.menu.picker1.props.mf then
      local ok, err = pcall(patchPicker, o.menu.picker1, o)
      if not ok then debugNote('patch_error', tostring(err)) end
    end
  end
end

return {

  load = function(mod_id)
    S.mod_id = mod_id
    debugNote('loaded', mod_id)
    ensureSprite()
    patchAlchemistClass()
    return true
  end,

  tock = function()
    patchExisting()
  end,

}
