-- Predictable Lilypads
-- When hopping across Stepping Stone lilypads with a gamepad, the game
-- re-assigns A / X / Y / B to the nearest pads after every hop, so the button
-- on a pad you were about to use can change mid-path.
-- With this mod the same pads are offered as in the base game, but a pad
-- keeps its button for as long as the game still offers it. Newly offered
-- pads get the buttons freed up by pads that are no longer offered.
-- The pad you just came from gets a button last, so pressing the same
-- button twice doesn't send you back the way you came.

local RANGE = 128 -- same range the game uses

game.predictable_lilypads = game.predictable_lilypads or {}
local S = game.predictable_lilypads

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

local function centre(o)
  return o.x + o.bbox.l + (o.bbox.w / 2), o.y + o.bbox.t + (o.bbox.h / 2)
end

local function usable(obj, current)
  if obj == nil or obj == current or obj.destroyed or obj.disabled or not obj.visible then return false end
  if type(obj.oid) ~= 'string' or not obj.oid:find('stepstone') then return false end
  local ox, oy = centre(obj)
  local px, py = centre(current)
  return tn.util.distance(ox, oy, px, py) < RANGE
end

-- reorder the game's choice so pads keep their buttons
local function steady(prev, from)
  local current = game.g.player.props.hopping_target
  local opts = game.g.stepstone_options
  -- slot 1 (A) is kept empty by the game when the central pool is in reach
  local reserved = opts[1] == nil and next(opts) ~= nil
  local out, used = {}, {}
  -- the game's own picks (nearest 2 big + 2 small pads): we only change
  -- which button each gets, never which pads are offered
  local picked = {}
  for b = 1, 4 do if opts[b] then picked[opts[b]] = true end end
  -- 1) pads that already had a button and the game still offers keep it
  for b = 1, 4 do
    local o = prev[b]
    if not (reserved and b == 1) and picked[o] and usable(o, current) then
      out[b] = o
      used[o] = true
    end
  end
  -- 2) the game's new picks (nearest first) fill the free buttons;
  --    the pad you just left goes last
  local queue, back = {}, nil
  for b = 1, 4 do
    local o = opts[b]
    if o and not used[o] then
      if o == from then back = o else queue[#queue + 1] = o end
    end
  end
  if back then queue[#queue + 1] = back end
  for b = 1, 4 do
    if out[b] == nil and not (reserved and b == 1) and #queue > 0 then
      out[b] = table.remove(queue, 1)
    end
  end
  game.g.stepstone_options = out
end

local function patch()
  local col = game.collision
  if col == nil or col.setStepstones == nil or col.sl_patched then return end
  local orig = col.setStepstones
  col.setStepstones = function(...)
    local prev = game.g.stepstone_options or {}
    local from = S.on
    local r = orig(...)
    if isActive() and game.g.player and game.g.player.props.hopping_target and S.hopping then
      local ok, err = pcall(steady, prev, from)
      if not ok then print('[Predictable Lilypads] ' .. tostring(err)) end
    end
    S.on = game.g.player and game.g.player.props.hopping_target
    S.hopping = true
    return r
  end
  col.sl_patched = true
end

return {
  load = function(mod_id)
    S.mod_id = mod_id
    patch()
    return true
  end,
  start = function() patch() end,
  -- off the pads: forget the old buttons so the next trip starts fresh
  step = function()
    local p = game.g.player
    if p and p.props.onpad == nil and not p.props.hopping then
      S.hopping = false
      S.on = nil
    end
  end,
}
