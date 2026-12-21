-- Friendly Frogs
-- Wild frogs no longer hop away when you walk up to them.
-- The game makes nearby frogs scatter in one of the player's timers (alarm 11),
-- skipping any frog whose 'timeout' flag is set. While that timer runs we set
-- the flag on nearby frogs, then put it straight back afterwards.
-- (Frogs hopping to you when you ribbit is now in the Ribbit Search mod.)

game.friendly_frogs = game.friendly_frogs or {}
local S = game.friendly_frogs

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

local function patch()
  local p = game.g and game.g.player
  if p == nil or p.alarm_scripts == nil or p.alarm_scripts[11] == nil then return end
  if p.friendly_frogs then return end
  local orig = p.alarm_scripts[11]
  p.alarm_scripts[11] = function(self, ...)
    if not isActive() then return orig(self, ...) end
    local calmed = {}
    for i = 1, #tn.internals.activeobjs do
      local o = tn.internals.activeobjs[i]
      if o and o.oid == 'frog' and o.props and not o.props.timeout and not o.props.pet
        and o.layer == self.layer and tn.util.distance(o.x + 8, o.y + 8, self.x + 8, self.y + 11) < 48 then
        o.props.timeout = true
        calmed[#calmed + 1] = o
      end
    end
    local ok, r1, r2 = pcall(orig, self, ...)
    for c = 1, #calmed do
      calmed[c].props.timeout = false
    end
    if not ok then error(r1, 0) end
    return r1, r2
  end
  p.friendly_frogs = true
end

return {
  load = function(mod_id)
    S.mod_id = mod_id
    patch()
    return true
  end,
  tock = function()
    patch()
  end,
}
