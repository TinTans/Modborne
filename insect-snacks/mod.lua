-- Insect Snacks
-- Select a caught insect on your hotbar and your frog holds it in its mouth.
-- Press the normal eat button (right click / X on Steam Deck) to eat it, just
-- like eating an insect in the world: tongue, poof, crunch and a buff top-up.
-- A wild insect within reach is still eaten first, exactly as in the base game.

game.insect_snacks = game.insect_snacks or {}
local S = game.insect_snacks
local EAT_TIME = 0.2 -- seconds for the insect to slide into the mouth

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

local function isInsect(item)
  return type(item) == 'string' and item:find('critter') == 1 and game.g.dictionary[item] ~= nil
end

-- the selected hotbar slot, only when nothing is being dragged with the cursor
local function heldSlot()
  local p = game.g.player
  if p == nil or game.g.hand == nil or game.g.hand.props.item ~= '' then return nil end
  local slot = p.menu.slots[p.props.highlighted]
  if slot and isInsect(slot.props.item) and slot.props.count > 0 then return slot end
  return nil
end

-- the player is in a normal state where holding/eating makes sense
local function playerFree()
  local p = game.g.player
  return game.g.game_state == 'GAME' and not game.g.paused and game.g.book == nil
    and p ~= nil and p.props.on_lift == nil and not p.props.sleeping and not p.props.sitting
    and not p.props.is_fishing and game.g.dev_photo_mode ~= true
end

-- where the insect sits: at the frog's mouth, same spot the tongue starts from
local function mouthPos()
  local p = game.g.player
  local mx = p.x + (p.scale_x == 1 and 13 or 3)
  local my = p.y + 9
  return mx, my
end

local function finishEating(oid)
  local p = game.g.player
  local mx, my = mouthPos()
  if game.g.progress.critters[oid] then
    if game.g.progress.critters[oid].eaten == 0 then
      game.class.notification:new('taste', oid, oid)
    end
    game.g.progress.critters[oid].eaten = game.g.progress.critters[oid].eaten + 1
  end
  game.g.psystem_aobj:create('poof', mx, my - 2, 20)
  p.props.hp = math.min(p.props.hp + 60, p.props.max_hp)
  game.g.audio:call('play', 'crunch')
  game.progress.checkAction('use', 'tongue')
  if game.g.dictionary[oid].taste then
    game.progress.checkAction('eat', game.g.dictionary[oid].taste)
  end
end

-- is there a wild insect where the tongue reaches? (same check as the game's eat)
local function wildInReach()
  local p = game.g.player
  local ptx = p.x + (p.scale_x == 1 and 21 or -4)
  local pty = p.y + 10
  for i = 1, #tn.internals.activeobjs do
    local obj = tn.internals.activeobjs[i]
    if obj and obj.oid and obj.oid:find('critter') == 1 and not (obj.props and obj.props.zen)
      and not obj.destroyed and tn.util.distance(ptx, pty, obj.x, obj.y) < 16 then
      return true
    end
  end
  return false
end

-- returns true if we ate the held insect (so the game's own eat is skipped)
local function tryEat()
  local p = game.g.player
  if not playerFree() then return false end
  if p.props.nom or not p.props.can_nom then return false end
  -- same rule as normal eating: not while stuck in deep water
  local ground = game.collision.getTile(p.x + 8, p.y + 20, p.layer)
  if ground == 'deep' and p.props.onpad == nil then return false end
  if wildInReach() then return false end
  local slot = heldSlot()
  if slot == nil then return false end
  local oid = slot.props.item
  slot:call('decr')
  -- tongue out, insect slides into the mouth, then crunch
  p.props.can_nom = false
  p.props.nom = true
  p:alarm(2, EAT_TIME)
  S.eating = { oid = oid, t = 0 }
  return true
end

-- hook the game's eat action (right click / gamepad X both call player 'eat')
local function patch()
  local p = game.g and game.g.player
  if p == nil or p.scripts == nil or p.scripts.eat == nil or p.insect_snacks then return end
  local orig = p.scripts.eat
  p.scripts.eat = function(self, ...)
    if isActive() and tryEat() then return end
    return orig(self, ...)
  end
  p.insect_snacks = true
end

local function drawInsect(oid, cx, cy, progress)
  local p = game.g.player
  local spr = 'sp_' .. oid
  local sprite = tn.internals.sprites[spr]
  if sprite == nil or sprite.frames == nil then return end
  local frames = #sprite.frames
  local frame = 1
  if frames > 1 then frame = 1 + (math.floor(love.timer.getTime() * 6) % frames) end
  local _, _, w, h = sprite.frames[frame]:getViewport()
  local mx, my = mouthPos()
  -- the insect floats a little way in front of the face, bobbing gently;
  -- while eating it gets pulled back into the mouth
  local FLOAT = 7
  local pull = (progress or 0) * (FLOAT + 2)
  local dir = p.scale_x == 1 and 1 or -1
  local bob = 0
  if not progress or progress == 0 then
    bob = math.floor(math.sin(love.timer.getTime() * 4) * 1.5 + 0.5)
  end
  local x = math.floor(mx - cx - (w / 2) + dir * (FLOAT - pull))
  local y = math.floor(my - cy - (h / 2) - 2 + bob)
  if dir == 1 then
    tn.draw.sprite(spr, frame, x, y)
  else
    tn.draw.sprite(spr, frame, x + w, y, 0, -1, 1)
  end
end

return {

  load = function(mod_id)
    S.mod_id = mod_id
    S.eating = nil
    patch()
    return true
  end,

  -- use button: gamepad A is passed to the game as a left click too
  tock = function()
    patch()
  end,

  step = function(dt)
    if S.eating then
      S.eating.t = S.eating.t + dt
      if S.eating.t >= EAT_TIME then
        local oid = S.eating.oid
        S.eating = nil
        if game.g.player and game.g.game_state == 'GAME' then finishEating(oid) end
      end
    end
  end,

  draw = function(dtype, cx, cy)
    if dtype ~= 'obj' or not isActive() then return end
    if not playerFree() then return end
    if S.eating then
      drawInsect(S.eating.oid, cx, cy, S.eating.t / EAT_TIME)
    else
      local slot = heldSlot()
      if slot then drawInsect(slot.props.item, cx, cy, 0) end
    end
  end,

}
