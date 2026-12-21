-- Bug Trap Icy Gale Fix
-- Fixes a bug in the game's Bug Trap: it means to treat "snow" bugs (the Icy
-- Gale) as "rain" bugs, but then compares against the original "snow" value,
-- so a trap can never catch one. While a trap looks for bugs, this mod makes
-- snow bugs count as rain bugs, exactly as the trap intended, then puts the
-- game's data straight back.

game.bug_trap_icy_gale_fix = game.bug_trap_icy_gale_fix or {}
local S = game.bug_trap_icy_gale_fix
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

-- every bug whose weather is 'snow'
local function snowBugs()
  local list = {}
  for c = 1, (game.g.critter_total or 0) do
    local def = game.g.dictionary['critter' .. tostring(c)]
    if def and type(def.conditions) == 'table' and def.conditions[3] == 'snow' then
      list[#list + 1] = def
    end
  end
  return list
end

local function wrap(orig)
  return function(self, ...)
    if not isActive() then return orig(self, ...) end
    local swapped = snowBugs()
    for _, def in ipairs(swapped) do def.conditions[3] = 'rain' end
    local ok, err = pcall(orig, self, ...)
    for _, def in ipairs(swapped) do def.conditions[3] = 'snow' end
    if not ok then error(err, 0) end
  end
end

-- traps copy their alarm scripts when made, so patch the ones already
-- placed (the save loads before mods) and the class for new ones
local function patchTrap(obj)
  if obj == nil or S.patched[obj] or obj.alarm_scripts == nil or obj.alarm_scripts[100] == nil then return end
  obj.alarm_scripts[100] = wrap(obj.alarm_scripts[100])
  S.patched[obj] = true
end

local function patchAll()
  local cls = game.class.bugtrap
  if cls and not cls.igtf_patched then
    local orig_new = cls.new
    cls.new = function(self, ...)
      local obj = orig_new(self, ...)
      pcall(patchTrap, obj)
      return obj
    end
    cls.igtf_patched = true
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
