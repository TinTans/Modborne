-- Release Deleted Frogs
-- When a frog sitting in the trash slot gets replaced by another deleted item,
-- the frog is released into the world (at the player's feet) instead of being
-- destroyed. Taking a frog back out of the trash still works as normal.

-- shared state lives on the game table so that re-activating the mod in the
-- same session doesn't wrap the game's functions twice
game.release_deleted_frogs = game.release_deleted_frogs or { suppress = 0 }
local S = game.release_deleted_frogs

-- is this mod still switched on in the Modding menu?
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

local function deepEqual(a, b)
  if a == b then return true end
  if type(a) ~= 'table' or type(b) ~= 'table' then return false end
  for k, v in pairs(a) do
    if not deepEqual(v, b[k]) then return false end
  end
  for k, _ in pairs(b) do
    if a[k] == nil then return false end
  end
  return true
end

-- scatter: a released frog hops away once or twice in a random direction,
-- so a pile of deleted frogs doesn't all sit on your feet. pjump makes the
-- game take the landing spot as the frog's new home (it wanders around it).
local function randomHop(frog)
  if frog == nil or frog.destroyed or frog.props.jumping then return false end
  local function off() return love.math.random(8, 24) * (love.math.random(2) == 1 and -1 or 1) end
  frog.props.pjump = true
  frog:call('hop', frog.x + off(), frog.y + off())
  return true
end

local function stepScatter()
  local list = S.scatter
  if list == nil then return end
  for i = #list, 1, -1 do
    local e = list[i]
    e.wait = e.wait - 1
    if e.frog.destroyed or e.hops <= 0 then
      table.remove(list, i)
    elseif e.wait <= 0 and not e.frog.props.jumping then
      if randomHop(e.frog) then e.hops = e.hops - 1 end
      e.wait = 6
    end
  end
end

-- spawn a frog the same way the game does when you release one from your hand
-- (see ev_mouse 'use frog item'), but at the player's position
local function releaseFrog(stats)
  local p = game.g.player
  if p == nil or stats == nil or stats.species == nil then return end
  local x, y = p.x, p.y
  local frog = game.class.frog:new(x, y, stats.species)
  frog.layer = p.layer
  frog.in_bounds = true
  frog.props.ground = game.collision.getTile(x + 8, y + 8, -1)
  frog.props.traits = tn.util.copy(stats)
  frog.props.floor_map = tn.util.ternary(frog.layer == 0, game.g.tilesets.floor0_col, game.g.tilesets.floor1_col)
  S.scatter = S.scatter or {}
  table.insert(S.scatter, { frog = frog, hops = love.math.random(1, 2), wait = 2 })
  game.progress.checkAction('release', 'frog')
  print('[Release Deleted Frogs] released a ' .. tostring(stats.species))
end

-- the game has two trash slots (normal + Steam Deck alt layout) that it copies
-- between. after releasing from one, clear the other if it holds the same frog
local function clearTwin(slot, stats)
  local p = game.g.player
  local twins = { p.utility and p.utility.slots[2], p.utility_alt and p.utility_alt.slots[2] }
  for t = 1, #twins do
    local twin = twins[t]
    if twin and twin ~= slot and twin.props.item == 'frog' and deepEqual(twin.props.stats, stats) then
      twin.props.item = ''
      twin.props.count = 0
      twin.props.stats = {}
    end
  end
end

-- wrap a trash slot's 'set' so a frog being replaced gets released
local function wrapTrashSlot(slot)
  if slot == nil or slot.scripts == nil or slot.scripts.set == nil then return end
  if slot.release_deleted_frogs then return end
  local orig_set = slot.scripts.set
  slot.scripts.set = function(self, item, amount, stats, prevent_change)
    local old_item = self.props.item
    local old_stats = self.props.stats
    orig_set(self, item, amount, stats, prevent_change)
    if old_item == 'frog' and S.suppress == 0 and stats ~= old_stats
      and game.g.game_state == 'GAME' and isActive() then
      releaseFrog(old_stats)
      clearTwin(self, old_stats)
    end
  end
  slot.release_deleted_frogs = true
end

-- while these run, trash slot changes are just the game copying or loading,
-- not a real delete, so don't release anything
local function wrapSuppress(obj, name)
  if obj.scripts == nil or obj.scripts[name] == nil then return end
  local orig = obj.scripts[name]
  obj.scripts[name] = function(...)
    S.suppress = S.suppress + 1
    local ok, r1, r2, r3 = pcall(orig, ...)
    S.suppress = S.suppress - 1
    if not ok then error(r1, 0) end
    return r1, r2, r3
  end
end

local function patch()
  local p = game.g and game.g.player
  if p == nil or p.utility == nil or p.utility_alt == nil then return end
  if not p.release_deleted_frogs then
    wrapSuppress(p, 'openInventory')
    wrapSuppress(p, 'closeInventory')
    wrapSuppress(p, 'load')
    p.release_deleted_frogs = true
  end
  wrapTrashSlot(p.utility.slots[2])
  wrapTrashSlot(p.utility_alt.slots[2])
end

return {

  load = function(mod_id)
    S.mod_id = mod_id
    S.suppress = 0
    S.scatter = nil
    patch()
    return true
  end,

  -- keep checking in case the player object gets rebuilt
  tock = function()
    patch()
  end,

  step = function()
    local ok, err = pcall(stepScatter)
    if not ok then S.scatter = nil; print('[Release Deleted Frogs] ' .. tostring(err)) end
  end,

}
