-- Bug Trap Piles
-- Leaf, Log and Stone Piles already double the bugs that spawn near them in
-- the wild. With this mod they help Bug Traps too: a trap within the same
-- range of a pile (128 pixels, about 8 tiles) catches 2 bugs each time it
-- catches one, for the same fuel. The pile shows in the corner of the trap's
-- tank picture, and the tank's tooltip says which pile is boosting it.

local RANGE = 128 -- same range the game uses for piles and wild bugs

game.bug_trap_piles = game.bug_trap_piles or {}
local S = game.bug_trap_piles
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

-- the nearest pile in range of the trap (or nil)
local function nearPile(trap)
  local objs = tn.internals.activeobjs
  local best, best_d = nil, RANGE + 1
  for i = 1, #objs do
    local o = objs[i]
    if o and not o.destroyed and type(o.oid) == 'string' and o.oid:find('bugpile') == 1 then
      local d = tn.util.distance(o.x + 8, o.y + 8, trap.x + 8, trap.y + 8)
      if d <= RANGE and d < best_d then best, best_d = o, d end
    end
  end
  return best
end

-- put n more of a bug into the trap's output slots (4 to 9), the same way
-- the trap does: a matching stack first, then an empty slot
local function addBug(trap, oid, n)
  local slots = trap.menu.slots
  local max = game.g.slot_max or 999
  for _ = 1, n do
    local done = false
    for o = 4, 9 do
      local s = slots[o]
      if s.props.item == oid and s.props.count < max then
        s:call('incr', 1)
        done = true
        break
      end
    end
    if not done then
      for o = 4, 9 do
        if slots[o].props.item == '' then
          slots[o]:call('set', oid, 1, {})
          done = true
          break
        end
      end
    end
    if not done then return end -- trap is full
  end
end

local function counts(trap)
  local c = {}
  for o = 4, 9 do
    local s = trap.menu.slots[o]
    if s and s.props.item ~= '' then
      c[s.props.item] = (c[s.props.item] or 0) + s.props.count
    end
  end
  return c
end

local function wrap(orig)
  return function(self, ...)
    if not isActive() or self.menu == nil or self.menu.slots == nil then return orig(self, ...) end
    local before = counts(self)
    orig(self, ...)
    if not nearPile(self) then return end
    local after = counts(self)
    for oid, n in pairs(after) do
      local gained = n - (before[oid] or 0)
      if gained > 0 then addBug(self, oid, gained) end
    end
  end
end

-- show the pile in the top right corner of the trap's tank picture,
-- and name it in the tank's tooltip
local function patchTank(trap)
  local tank = trap.menu and trap.menu.props and trap.menu.props.tank
  if tank == nil or tank.scripts == nil or tank.btp_patched then return end
  local orig_draw = tank.scripts.draw
  tank.scripts.draw = function(self, x, y, ...)
    local r = orig_draw(self, x, y, ...)
    if isActive() then
      local pile = nearPile(trap)
      if pile and tn.internals.sprites['sp_' .. pile.oid] then
        tn.draw.sprite('sp_' .. pile.oid, 1, x + 46, y + 5)
      end
    end
    return r
  end
  local orig_tip = tank.scripts.tooltip
  tank.scripts.tooltip = function(self, ...)
    local tip = orig_tip(self, ...)
    if isActive() and type(tip) == 'table' and type(tip.extra) == 'table' then
      local pile = nearPile(trap)
      if pile then
        local name = game.g.locale[pile.oid .. '_name'] or 'Bug pile'
        table.insert(tip.extra, { text = 'Boosted by:', color = { 67, 99, 117 } })
        table.insert(tip.extra, { text = name .. ' (x2 bugs)', color = game.g.colors.font_green })
      end
    end
    return tip
  end
  tank.btp_patched = true
end

local function patchTrap(obj)
  if obj == nil or S.patched[obj] or obj.alarm_scripts == nil or obj.alarm_scripts[100] == nil then return end
  obj.alarm_scripts[100] = wrap(obj.alarm_scripts[100])
  pcall(patchTank, obj)
  S.patched[obj] = true
end

local function patchAll()
  local cls = game.class.bugtrap
  if cls and not cls.btp_patched then
    local orig_new = cls.new
    cls.new = function(self, ...)
      local obj = orig_new(self, ...)
      pcall(patchTrap, obj)
      return obj
    end
    cls.btp_patched = true
  end
  local objs = tn.internals.activeobjs
  if objs == nil then return end
  for i = 1, #objs do
    local o = objs[i]
    if o and o.oid == 'bugtrap' and not S.patched[o] then pcall(patchTrap, o) end
  end
end

return {
  load = function(mod_id)
    S.mod_id = mod_id
    patchAll()
    return true
  end,
  start = function() patchAll() end,
  tock = function() patchAll() end,
}
