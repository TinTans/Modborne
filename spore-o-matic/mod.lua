-- Spore-O-Matic
-- A 3x3 croakwork machine: the Spore Printer, Spore Cultivator, Masher and
-- Alchemist bolted together. Fill up to 3 spore pairs and press Craft: it
-- prints them, grows them, mashes them and mixes the powders into one Magic
-- Mud, made exactly like the Alchemist makes it.
--  * Spores: the stored spores show in their own window where your inventory
--    usually is, and the 6 pair slots in the machine. Move piles between them
--    like inventory slots (pick up, put down, swap, split; X / shift click
--    sends a pile to the next empty pair slot, or back into storage). Crate
--    swaps the storage window for your inventory, to put spores in or out.
--  * Frogs: 4 max Ribbit, max + min Umbrage, max + min Saturation.
--  * Fuel: each craft uses 1 Bucket, 1 Bucket Of Mud, 1 compost, 1 log and
--    1 Spore Paper. Craft takes the spores and fuel straight away.
-- Made at Ribbert's in stages: 3 Spore Printers = Laser Jet, 3 Spore
-- Cultivators = Small Garden, 3 Mashers = Stomper, those 3 = Croakwork
-- Contraption, and the Contraption + an Alchemist = Spore-O-Matic.
-- All the art is drawn while the game runs, from the game's own sprites.

local OID = 'tt_sporomatic' -- (must not contain 'spore', 'mushroom', 'powder', 'crate' or 'box')
local LASER, GARDEN, STOMPER, CROAK = 'tt_laserjet', 'tt_sgarden', 'tt_stomper', 'tt_croakwork'
local PARTS = { LASER, GARDEN, STOMPER, CROAK }

game.spore_o_matic = game.spore_o_matic or {}
local S = game.spore_o_matic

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
-- art: the 48x48 machine (idle + 8 working frames) and 16x16 icons, drawn
-- pixel by pixel from the game's own printer, cultivator, alchemist and fan
-------------------------------------------------------------------------------

local C = {
  O = { 32, 48, 54 }, W1 = { 69, 56, 77 }, W2 = { 94, 75, 94 }, W3 = { 125, 96, 110 }, W4 = { 150, 120, 129 },
  G1 = { 45, 77, 75 }, G2 = { 66, 110, 97 }, G3 = { 79, 125, 105 }, WH = { 233, 230, 226 },
  P1 = { 140, 59, 82 }, P2 = { 182, 90, 112 }, P3 = { 214, 145, 162 }, BR = { 160, 130, 90 },
  DK = { 120, 95, 60 }, RED = { 220, 60, 60 }, RED2 = { 255, 150, 130 }, MB = { 59, 129, 209 },
  SOIL = { 59, 47, 67 }, SPILL = { 84, 34, 52 },
}
local FRAMES = 8
local TOP = 14 -- room above the machine for the chimney smoke

local function buf(w, h) return { w = w, h = h } end

local function put(b, x, y, c, alpha)
  if x < 0 or y < 0 or x >= b.w or y >= b.h then return end
  local a = ((c[4] or 255) / 255) * (alpha or 1)
  if a <= 0 then return end
  local i = y * b.w + x + 1
  local o = b[i]
  local r0, g0, b0 = 0, 0, 0
  if o then r0, g0, b0 = o[1], o[2], o[3] end
  b[i] = { math.floor(r0 * (1 - a) + c[1] * a), math.floor(g0 * (1 - a) + c[2] * a), math.floor(b0 * (1 - a) + c[3] * a), 255 }
end

local function get(b, x, y)
  if x < 0 or y < 0 or x >= b.w or y >= b.h then return nil end
  return b[y * b.w + x + 1]
end

local function clearPx(b, x, y) b[y * b.w + x + 1] = nil end

local function same(p, c) return p ~= nil and p[1] == c[1] and p[2] == c[2] and p[3] == c[3] end

local function rect(b, x, y, w, h, c)
  for yy = y, y + h - 1 do for xx = x, x + w - 1 do put(b, xx, yy, c) end end
end

local function box(b, x, y, w, h, fill, outline)
  rect(b, x, y, w, h, outline or C.O)
  rect(b, x + 1, y + 1, w - 2, h - 2, fill)
end

local function hpipe(b, x1, x2, y, collar)
  for x = x1, x2 do
    local col = { C.G1, C.G3, C.G2, C.G2, C.G2, C.G1 }
    if x == collar then col = { C.G1, C.G3, C.G3, C.G1, C.G3, C.G1 } end
    for i = 1, 6 do put(b, x, y + i - 1, col[i]) end
  end
end

local function vpipe(b, x, y1, y2, collar)
  for y = y1, y2 do
    local col = { C.G1, C.G3, C.G2, C.G2, C.G2, C.G1 }
    if y == collar then col = { C.G1, C.G3, C.G3, C.G1, C.G3, C.G1 } end
    for i = 1, 6 do put(b, x + i - 1, y, col[i]) end
  end
end

local function grid(b, rows, x0, y0, pal)
  for yy, row in ipairs(rows) do
    for xx = 1, #row do
      local c = pal[row:sub(xx, xx)]
      if c then put(b, x0 + xx - 1, y0 + yy - 1, c) end
    end
  end
end

local function elbow(b, x, y)
  grid(b, { '.GGGG.', 'GllmmG', 'GlmmmG', 'GmmmmG', 'GmmmmG', '.GGGG.' }, x, y, { G = C.G1, l = C.G3, m = C.G2 })
end

-- copy rows of a game sprite (rows: list of source rows, 0-based) to x, y
local function blit(b, src, x, y, rows)
  if src == nil then return end
  local list = rows
  if list == nil then
    list = {}
    for r = 0, src.h - 1 do list[#list + 1] = r end
  end
  for i, r in ipairs(list) do
    for xx = 0, src.w - 1 do
      local p = get(src, xx, r)
      if p and p[4] > 0 then put(b, x + xx, y + i - 1, p) end
    end
  end
end

-- the game's style: a hard dark outline only round the outside; the lines
-- inside are a darker shade of the colours they sit between
local function soften(b)
  local n = b.w
  local src = {}
  for i = 1, b.w * b.h do src[i] = b[i] end
  local function at(x, y)
    if x < 0 or y < 0 or x >= n or y >= b.h then return nil end
    return src[y * n + x + 1]
  end
  local function dark(p) return p[1] + p[2] + p[3] < 150 end
  for y = 0, b.h - 1 do
    for x = 0, n - 1 do
      local p = at(x, y)
      if p then
        local outer = at(x + 1, y) == nil or at(x - 1, y) == nil or at(x, y + 1) == nil or at(x, y - 1) == nil
        if outer then
          if p[1] + p[2] + p[3] < 210 then b[y * n + x + 1] = { C.O[1], C.O[2], C.O[3], 255 }
          elseif same(p, C.P1) then b[y * n + x + 1] = { C.SPILL[1], C.SPILL[2], C.SPILL[3], 255 } end
        elseif dark(p) then
          -- shade of the colour most of its neighbours have (sides count double)
          local votes, order = {}, {}
          for dx = -1, 1 do
            for dy = -1, 1 do
              if dx ~= 0 or dy ~= 0 then
                local q = at(x + dx, y + dy)
                if q and not dark(q) and not same(q, C.G1) then
                  local k = q[1] .. ',' .. q[2] .. ',' .. q[3]
                  if votes[k] == nil then votes[k] = 0; order[#order + 1] = { k, q } end
                  votes[k] = votes[k] + ((dx == 0 or dy == 0) and 2 or 1)
                end
              end
            end
          end
          local best, bv = nil, -1
          for _, e in ipairs(order) do
            if votes[e[1]] > bv then best, bv = e[2], votes[e[1]] end
          end
          if best then
            b[y * n + x + 1] = { math.floor(best[1] * 0.66), math.floor(best[2] * 0.66), math.floor(best[3] * 0.66), 255 }
          end
        end
      end
    end
  end
end

-- the climate-control fan's rim with our own 4 blades, turned t * 22.5 degrees
local function fan(b, src, x0, y0, t)
  if src == nil then return end
  local cx, cy = 6.5, 7.0
  for y = 0, src.h - 1 do
    for x = 0, src.w - 1 do
      local p = get(src, x, y)
      local dx, dy = x - cx, y - cy
      local r = math.sqrt(dx * dx + dy * dy)
      if r <= 4.7 then
        local ang = (math.deg(math.atan2(dy, dx)) - t * 22.5) % 90
        if r < 1.2 then p = C.G2
        elseif ang < 32 then p = C.G1
        elseif ang < 44 then p = C.G2
        else p = C.G3 end
      end
      if p and (p[4] == nil or p[4] > 0) then put(b, x0 + x, y0 + y, p) end
    end
  end
end

-- the Stomper: a crossbar on two rails over the masher's base and its mushroom
local PRESS = {
  '.OOOOOOOOOOOOOO.', '.OcBccccccccBcO.', '.ObbbbbbbbbbbbO.',
  '.OaO........OaO.', '.OaO........OaO.', '.OaO........OaO.', '.OaO........OaO.',
  '.OaO........OaO.', '.OaO........OaO.', '.OaO........OaO.', '.OaO.OLLLLO.OaO.',
  'OOOOOOOwwOOOOOOO', 'ObababababababaO', 'OabababababababO', 'OaaaaaaaaaaaaaaO', '.OOO........OOO.',
}
local PRESS_PAL = { O = C.O, a = C.G1, b = C.G2, c = C.G3, B = C.BR, D = C.DK, L = C.MB, w = C.WH }

local function press(b, x0, y0, lift)
  -- lift 0: head down on the mushroom (squashed), 1: just above it, 2: up high
  grid(b, PRESS, x0, y0, PRESS_PAL)
  local top = 6 - lift
  for y = 3, top - 1 do grid(b, { 'OBDO' }, x0 + 6, y0 + y, PRESS_PAL) end
  grid(b, { 'OOOOOOOOOO', 'OcccccbbbO', 'ObbbbbbbbO', 'OaaaaaaaaO', 'OOOOOOOOOO' }, x0 + 3, y0 + top, PRESS_PAL)
  if lift == 0 then grid(b, { 'LLLL' }, x0 + 6, y0 + 11, PRESS_PAL) end
end

local LIFT = { 0, 1, 1, 2, 2, 2, 0, 0 }

local function machineFrame(SRC, t, working)
  local b = buf(48, 48)
  -- deck: top + front, with a loose plank on top
  box(b, 1, 28, 46, 18, C.W3)
  rect(b, 2, 29, 44, 8, C.W4)
  for x = 2, 45 do put(b, x, 37, C.O) end
  rect(b, 2, 38, 44, 7, C.W2)
  for _, px in ipairs({ 9, 20, 31, 40 }) do for y = 38, 44 do put(b, px, y, C.W1) end end
  for x = 2, 45, 7 do for y = 29, 36 do put(b, x, y, C.W3) end end
  box(b, 33, 26, 14, 4, C.W4)
  put(b, 35, 27, C.BR); put(b, 44, 27, C.BR)
  for _, p in ipairs({ { 4, 40 }, { 15, 42 }, { 26, 40 }, { 37, 42 }, { 43, 40 } }) do put(b, p[1], p[2], C.BR) end
  -- wheels
  for _, lx in ipairs({ 9, 22, 42 }) do
    box(b, lx, 44, 4, 4, C.W1)
    put(b, lx, 44, C.W2); put(b, lx + 3, 44, C.W2)
    clearPx(b, lx, 47); clearPx(b, lx + 3, 47)
  end
  -- pipes first, so the machines sit on them
  hpipe(b, 10, 22, 20, 14)
  vpipe(b, 26, 2, 9, 5)
  elbow(b, 26, 0)
  hpipe(b, 29, 37, 0, 33)
  elbow(b, 36, 0)
  vpipe(b, 36, 3, 18, 9)
  vpipe(b, 41, 22, 32, 27)
  for xx = 41, 46 do put(b, xx, 21, C.G1) end
  elbow(b, 41, 31)
  hpipe(b, 26, 42, 31, 36)
  -- crate under the cultivator, with the fan
  box(b, 15, 18, 18, 12, C.W2)
  for y = 19, 28 do put(b, 23, y, C.W1) end
  rect(b, 16, 19, 16, 1, C.W3)
  fan(b, SRC.fan, 17, 18, t)
  -- the Laser Jet (spore printer), its paper slot glowing red while working
  blit(b, SRC.printer, 0, 15)
  if working then
    for x = 5, 10 do put(b, x, 24, C.RED) end
    put(b, 5 + t % 6, 24, C.RED2)
  end
  -- the Small Garden (spore cultivator), seen lower: its tray is squashed
  blit(b, SRC.scult, 16, 6, { 0, 1, 2, 3, 4, 5, 9, 10, 11, 12, 13, 14, 15 })
  -- chimney out of its soil, bending left and back up to a cap
  local mask = {}
  local function m(x, y) mask[y * 64 + x] = true end
  local function inMask(x, y) return mask[y * 64 + x] == true end
  for y = 4, 11 do for x = 20, 24 do m(x, y) end end
  for y = 4, 8 do for x = 9, 24 do m(x, y) end end
  for y = 1, 8 do for x = 9, 13 do m(x, y) end end
  for _, p in ipairs({ { 9, 8 }, { 10, 8 }, { 9, 7 }, { 24, 4 }, { 23, 4 }, { 24, 5 } }) do mask[p[2] * 64 + p[1]] = nil end
  for y = 0, 12 do
    for x = 0, 30 do
      if inMask(x, y) then
        local edge = not (inMask(x + 1, y) and inMask(x - 1, y) and inMask(x, y + 1) and inMask(x, y - 1))
        if edge then put(b, x, y, C.G1)
        elseif (x == 10 and y <= 6) or (y == 5 and x >= 11 and x <= 21) or (x == 21 and y >= 5) or (x == 11 and y == 6) then put(b, x, y, C.G3)
        else put(b, x, y, C.G2) end
      end
    end
  end
  box(b, 8, 0, 7, 2, C.G3, C.G1)
  put(b, 19, 11, C.SOIL); put(b, 24, 11, C.SOIL)
  rect(b, 19, 11, 6, 1, C.SOIL)
  put(b, 25, 10, C.SOIL)
  -- the Stomper, where the masher would be
  press(b, 32, 14, working and LIFT[t + 1] or 1)
  -- collar + blinking lamp on the pipe out of the cultivator
  box(b, 30, 0, 4, 8, C.G3, C.G1)
  put(b, 31, 2, C.BR); put(b, 31, 5, C.BR)
  put(b, 31, 6, (working and t < 4) and { 250, 200, 80 } or { 120, 90, 50 })
  -- clamp from the crate gripping the printer's lid (presses while working)
  local d = working and (math.floor(t / 2) % 2) or 0
  box(b, 12, 11, 7, 8, C.G2, C.G1)
  rect(b, 13, 12, 1, 6, C.G3); put(b, 17, 17, C.G1)
  box(b, 18, 13, 4, 5, C.G3, C.G1)
  put(b, 19, 14, C.BR); put(b, 19, 16, C.BR)
  for x = 5, 11 do put(b, x, 12, C.O); put(b, x, 13, C.BR); put(b, x, 14, C.DK); put(b, x, 15, C.O) end
  box(b, 3, 12, 4, 6 + d, C.G2, C.G1)
  box(b, 1, 17 + d, 10, 3, C.G3, C.G1)
  put(b, 3, 18 + d, C.BR); put(b, 8, 18 + d, C.BR)
  for _, tx in ipairs({ 2, 4, 6, 8 }) do put(b, tx, 20 + d, C.G1) end
  for _, tx in ipairs({ 2, 6 }) do put(b, tx, 21 + d, C.G1) end
  -- hose printer -> crate
  for x = 11, 17 do put(b, x, 25, C.G1); put(b, x, 26, C.G3); put(b, x, 27, C.G2); put(b, x, 28, C.G1) end
  for y = 25, 28 do put(b, 14, y, (y == 26 or y == 27) and C.G3 or C.G1) end
  -- piston rod crate -> Stomper
  for x = 30, 36 do put(b, x, 23, C.O); put(b, x, 24, C.BR); put(b, x, 25, C.O) end
  for _, j in ipairs({ { 29, 22 }, { 35, 22 } }) do
    rect(b, j[1], j[2], 3, 4, C.O); put(b, j[1] + 1, j[2] + 1, C.G3); put(b, j[1] + 1, j[2] + 2, C.G2)
  end
  -- clamps on the feet
  for _, cl in ipairs({ { 1, 29, 14 }, { 33, 29, 13 } }) do
    rect(b, cl[1], cl[2], cl[3], 2, C.G1); rect(b, cl[1] + 1, cl[2], cl[3] - 2, 1, C.G3)
    put(b, cl[1] + 1, cl[2] + 1, C.BR); put(b, cl[1] + cl[3] - 2, cl[2] + 1, C.BR)
  end
  -- the Alchemist's cauldron in front
  blit(b, SRC.alch, 16, 28)
  if working then
    -- the shine on its mud drifts about, and bubbles pop
    local liquid = {}
    for y = 31, 35 do
      for x = 17, 30 do
        local p = get(b, x, y)
        if same(p, C.P2) or same(p, C.P3) then liquid[y * 64 + x] = true; put(b, x, y, C.P2) end
      end
    end
    local drift = { 0, 0, 1, 1, 1, 0, 0, -1 }
    for i, h in ipairs({ { 25, 32 }, { 20, 33 }, { 23, 33 }, { 26, 34 } }) do
      local dx = drift[((t + (i - 1) * 3) % 8) + 1]
      if not liquid[h[2] * 64 + h[1] + dx] then dx = 0 end
      put(b, h[1] + dx, h[2], C.P3)
    end
    for _, bb in ipairs({ { 21, 33, 0 }, { 26, 32, 4 } }) do
      local k = (t - bb[3]) % 8
      if k == 1 then put(b, bb[1], bb[2], C.P3)
      elseif k == 2 then put(b, bb[1], bb[2], C.P3); put(b, bb[1] + 1, bb[2], C.P3)
      elseif k == 3 then put(b, bb[1], bb[2] - 1, C.WH) end
    end
  end
  -- mud leaking out of a spout on the left into a puddle
  hpipe(b, 1, 8, 30, 5)
  for yy = 30, 35 do put(b, 0, yy, C.G1) end
  for yy = 29, 36 do put(b, 8, yy, C.G1); put(b, 9, yy, C.G1) end
  for yy = 30, 35 do put(b, 8, yy, C.G3) end
  put(b, 8, 31, C.BR); put(b, 8, 34, C.BR)
  rect(b, 1, 33, 3, 3, C.P1)
  put(b, 2, 33, C.P2); put(b, 2, 35, C.P3)
  grid(b, { '..MMMMM...', '.MmmPmmMM.', 'MmmmmmpmmM', '.MMmmmmMM.' }, 0, 43, { M = C.P1, m = C.P2, P = C.P3, p = C.P1 })
  for x = 2, 8 do put(b, x, 47, C.P1) end
  if working then
    for y = 36, 45 do
      put(b, 1, y, C.P1); put(b, 2, y, ((y - t) % 8 == 3) and C.P3 or C.P2)
      put(b, 3, y, ((y - t) % 4 == 0) and C.P3 or C.P2); put(b, 4, y, C.P1)
    end
    local rip = { { { 5, 44 }, { 5, 45 } }, { { 6, 44 }, { 6, 46 } }, { { 7, 44 }, { 7, 46 } }, { { 8, 45 } } }
    for _, p in ipairs(rip[(t % 4) + 1]) do put(b, p[1], p[2], C.P3) end
  else
    put(b, 1, 36, C.P1); put(b, 2, 36, C.P2); put(b, 3, 36, C.P1); put(b, 2, 37, C.P1)
  end
  clearPx(b, 32, 18)
  soften(b)
  return b
end

-- smoke puffs out of the chimney, drifting up and left (above the machine)
local function smoke(out, ox, t)
  for _, start in ipairs({ 0, 4 }) do
    local k = (t - start) % 8
    local px, py = ox + 11 - math.floor(k * 2 / 3), TOP - 2 - math.floor(k * 3 / 2)
    local a = (1.0 - k / 10) * 0.9
    local pts
    if k < 2 then pts = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }
    elseif k < 5 then pts = { { 0, -1 }, { -1, 0 }, { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, -1 }, { 1, 1 }, { -1, 1 }, { 2, 0 } }
    else
      pts = {}
      for xx = -1, 2 do for yy = -1, 2 do
        if not ((xx == -1 or xx == 2) and (yy == -1 or yy == 2)) then pts[#pts + 1] = { xx, yy } end
      end end
    end
    local low = -9
    for _, p in ipairs(pts) do if p[2] > low then low = p[2] end end
    for _, p in ipairs(pts) do
      local shade = p[2] == low and { 205, 205, 212 } or { 235, 235, 240 }
      local x, y = px + p[1], py + p[2]
      if x >= 0 and y >= 0 and x < out.w and y < TOP then
        out[y * out.w + x + 1] = { shade[1], shade[2], shade[3], math.floor(a * 255) }
      end
    end
  end
end

-- 16x16 item icons
local IPAL = { O = C.O, a = C.G1, b = C.G2, c = C.G3, B = C.BR, D = C.DK, r = { 200, 70, 60 },
  h = { 245, 160, 140 }, s = { 226, 205, 175 }, w = C.WH, R = C.RED, S = C.SOIL, L = C.MB }

local function iconLaser(SRC)
  local b = buf(16, 16)
  blit(b, SRC.printer_i, 0, 5, { 3, 4, 5, 7, 8, 9, 10, 11, 12, 13, 14 })
  for x = 5, 10 do put(b, x, 10, C.RED) end
  put(b, 7, 10, C.RED2); put(b, 8, 10, C.RED2)
  soften(b)
  grid(b, { '..OOOO.....OOOO.', '..ObbOBBBBBOccO.', '..ObbODDDDDObbO.', 'OOOOOOOOOO.ObbO.',
    'OcBccccBcO.ObbO.', 'OOaOaOaOaO.OOOO.' }, 0, 0, IPAL)
  return b
end

local function iconGarden(SRC)
  local b = buf(16, 16)
  blit(b, SRC.scult_i, 0, 3, { 0, 1, 2, 3, 4, 5, 9, 10, 11, 12, 13, 14, 15 })
  rect(b, 1, 12, 14, 1, C.G1); rect(b, 1, 13, 14, 1, C.G3)
  put(b, 2, 13, C.BR); put(b, 13, 13, C.BR)
  soften(b)
  local mask, stripe = {}, {}
  for x = 8, 11 do for y = 2, 7 do mask[y * 64 + x] = true end end
  for x = 8, 14 do for y = 2, 5 do mask[y * 64 + x] = true end end
  for x = 11, 14 do for y = 0, 5 do mask[y * 64 + x] = true end end
  for y = 3, 6 do stripe[y * 64 + 9] = true end
  for x = 9, 11 do stripe[3 * 64 + x] = true end
  for y = 1, 3 do stripe[y * 64 + 12] = true end
  for y = 0, 15 do
    for x = 0, 15 do
      if mask[y * 64 + x] then
        local edge = not (mask[y * 64 + x + 1] and mask[y * 64 + x - 1] and mask[(y + 1) * 64 + x] and mask[(y - 1) * 64 + x])
        put(b, x, y, edge and C.G1 or (stripe[y * 64 + x] and C.G3 or C.G2))
      end
    end
  end
  rect(b, 10, 0, 6, 1, C.G1); rect(b, 11, 0, 4, 1, C.G3)
  grid(b, { '.OOOO.', 'OrhhrO', 'OrrrrO', 'OOOOOO', '.OssO.', '.OssO.' }, 2, 1, IPAL)
  return b
end

local function iconStomper()
  local b = buf(16, 16)
  press(b, 0, 0, 1)
  soften(b)
  return b
end

local function iconCroak()
  local b = buf(16, 16)
  box(b, 1, 5, 14, 10, C.G2, C.O)
  rect(b, 2, 6, 12, 1, C.G3)
  put(b, 2, 13, C.BR); put(b, 13, 13, C.BR); put(b, 13, 7, C.BR)
  local gear = { '..b.b..', '.bbbbb.', 'bbdddbb', '.bd.db.', 'bbdddbb', '.bbbbb.', '..b.b..' }
  for yy, row in ipairs(gear) do
    for xx = 1, #row do
      local ch = row:sub(xx, xx)
      if ch == 'b' then put(b, 3 + xx, 6 + yy, C.BR)
      elseif ch == 'd' then put(b, 3 + xx, 6 + yy, C.DK)
      elseif ch == '.' and xx >= 3 and xx <= 5 and yy >= 3 and yy <= 5 then put(b, 3 + xx, 6 + yy, C.G1) end
    end
  end
  for _, ex in ipairs({ 3, 9 }) do
    box(b, ex, 1, 4, 5, C.G3, C.O)
    put(b, ex + 1, 2, C.WH); put(b, ex + 2, 2, C.WH); put(b, ex + 1, 3, C.WH); put(b, ex + 2, 3, C.O)
  end
  rect(b, 2, 5, 12, 1, C.O)
  soften(b)
  for y = 9, 12 do put(b, 15, y, C.G1) end
  rect(b, 14, 8, 2, 1, C.G1); rect(b, 14, 13, 2, 1, C.G1)
  put(b, 14, 9, C.G3); put(b, 14, 10, C.G2); put(b, 14, 11, C.G2); put(b, 14, 12, C.G2)
  return b
end

local function iconMachine(SRC)
  local b = buf(16, 16)
  box(b, 11, 1, 4, 5, C.G2, C.G1); put(b, 12, 2, C.G3); put(b, 12, 3, C.G3)
  box(b, 10, 0, 6, 2, C.G3, C.G1)
  blit(b, SRC.alch_i, 1, 2)
  for x = 0, 3 do put(b, x, 7, C.G1); put(b, x, 8, C.G3); put(b, x, 9, C.G2); put(b, x, 10, C.G1) end
  put(b, 0, 8, C.G1); put(b, 0, 9, C.G1)
  for y = 11, 13 do put(b, 0, y, C.P1); put(b, 1, y, y == 12 and C.P3 or C.P2); put(b, 2, y, C.P1) end
  for x = 0, 5 do put(b, x, 14, (x > 0 and x < 5) and C.P2 or C.P1) end
  put(b, 2, 14, C.P3)
  for x = 1, 4 do put(b, x, 15, C.P1) end
  soften(b)
  return b
end

-- read a game sprite's first frame back from the GPU, exactly as stored
local function grab(name)
  local s = tn.internals.sprites[name]
  if not (s and s.frames and s.frames[1] and s.texture) then return nil end
  local _, _, w, h = s.frames[1]:getViewport()
  local cv = love.graphics.newCanvas(w, h)
  love.graphics.push('all')
  love.graphics.setCanvas(cv)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setShader()
  love.graphics.setBlendMode('replace', 'premultiplied')
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(s.texture, s.frames[1], 0, 0)
  love.graphics.pop()
  local data = cv:newImageData()
  local b = buf(w, h)
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local r, g, bl, a = data:getPixel(x, y)
      if a > 0 then
        b[y * w + x + 1] = { math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(bl * 255 + 0.5), math.floor(a * 255 + 0.5) }
      end
    end
  end
  return b
end

local TEX_W, TEX_H = 48 * (FRAMES + 1), 48 + TOP + 16

local function buildSprites()
  if tn.internals.sprites['sp_' .. OID] then return true end
  local SRC = {
    printer = grab('sp_printer'), scult = grab('sp_scultivator'), alch = grab('sp_alchemist'),
    fan = grab('sp_decor200'), printer_i = grab('sp_printer_item'), scult_i = grab('sp_scultivator_item'),
    alch_i = grab('sp_alchemist_item'),
  }
  for _, v in pairs({ 'printer', 'scult', 'alch', 'fan', 'printer_i', 'scult_i', 'alch_i' }) do
    if SRC[v] == nil then return false end
  end
  local data = love.image.newImageData(TEX_W, TEX_H)
  local function paste(b, ox, oy, white)
    for y = 0, b.h - 1 do
      for x = 0, b.w - 1 do
        local p = b[y * b.w + x + 1]
        if p and p[4] > 0 then
          if white then data:setPixel(ox + x, oy + y, 1, 1, 1, 1)
          else data:setPixel(ox + x, oy + y, p[1] / 255, p[2] / 255, p[3] / 255, p[4] / 255) end
        end
      end
    end
  end
  -- frame 1 idle, frames 2-9 working (each 48 x 62, machine at y 14)
  for f = 0, FRAMES do
    local working = f > 0
    local t = working and (f - 1) or 0
    local top = buf(48, TOP)
    if working then smoke(top, 0, t) end
    paste(top, f * 48, 0)
    paste(machineFrame(SRC, t, working), f * 48, TOP)
  end
  -- icons (normal + white outline frame) along the bottom
  local icons = { iconLaser(SRC), iconGarden(SRC), iconStomper(), iconCroak(), iconMachine(SRC) }
  for i, b in ipairs(icons) do
    paste(b, (i - 1) * 32, 48 + TOP)
    paste(b, (i - 1) * 32 + 16, 48 + TOP, true)
  end
  local img = love.graphics.newImage(data)
  img:setFilter('nearest', 'nearest')
  tn.internals.textures['sporomatic_tex'] = { id = 'sporomatic_tex', image = img }
  tn.class.sprite:new('sp_tt_som_anim', 'sporomatic_tex', 0, 0, 48, 48 + TOP, FRAMES + 1)
  for i, oid in ipairs({ LASER, GARDEN, STOMPER, CROAK, OID }) do
    tn.class.sprite:new('sp_' .. oid .. '_item', 'sporomatic_tex', (i - 1) * 32, 48 + TOP, 16, 16, 2)
  end
  -- 12x12 filter buttons: normal / hover / on / on + hover (as the Spore Tester's)
  local canvas = love.graphics.newCanvas(48, 12)
  canvas:setFilter('nearest', 'nearest')
  love.graphics.push('all')
  love.graphics.setCanvas(canvas)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setShader()
  -- (croak greens: off dark, on bright)
  local fills = { { 0.18, 0.30, 0.29 }, { 0.26, 0.43, 0.38 }, { 0.31, 0.70, 0.46 }, { 0.45, 0.82, 0.58 } }
  for f = 1, 4 do
    local ox = (f - 1) * 12
    love.graphics.setColor(0.125, 0.19, 0.21, 1)
    love.graphics.rectangle('fill', ox + 1, 0, 10, 12)
    love.graphics.rectangle('fill', ox, 1, 12, 10)
    love.graphics.setColor(fills[f][1], fills[f][2], fills[f][3], 1)
    love.graphics.rectangle('fill', ox + 1, 1, 10, 10)
  end
  love.graphics.pop()
  tn.internals.textures['sporomatic_btn'] = { id = 'sporomatic_btn', image = canvas }
  tn.class.sprite:new('sp_tt_som_btn', 'sporomatic_btn', 0, 0, 12, 12, 4)
  -- the placed machine last (its existence means "all built"): the idle
  -- frame without the smoke room, 48x48, which also makes it 3x3 tiles
  tn.class.sprite:new('sp_' .. OID, 'sporomatic_tex', 0, TOP, 48, 48, 1)
  return true
end

-- the croakwork window without the dark item strip along its bottom: its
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
  local id = 'sp_tt_som_' .. src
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

-------------------------------------------------------------------------------
-- layout
-------------------------------------------------------------------------------

local W = 199                           -- (all pages: wider goes under the Steam Deck button hints)
local MAIN_W = W
-- (croakwork menus need 68 or more: the bottom of the frame is 54 tall)
local VIEW_H = { main = 110, spores = 110, frogs = 68, fuel = 68, crate = 112 }
local ROW_Y = { 16, 39, 62 }
local PAIR_X = { 30, 53 }               -- main: the pairs
local COL_X = { 83, 113, 143 }          -- prints, mushrooms, powders
local ARROW_X = { 74, 104, 134, 164 } -- (short 8 px arrows)
local MUD_X, MUD_Y = 173, 39
local CRAFT_X, CRAFT_Y = 30, 86
local BACK_X, BACK_Y = W - 36, 16
-- spores page (the stored spores are in a window of their own)
local TRAITS = { 'a', 'n', 'o', 'u', 'r', 'e', 's' }
local MODES = { '+', '-', 'x' }
local BTN = 12
local SP_PAIR_X = { 6, 29 }
local SP_ROW_Y = { 32, 55, 78 }
local SP_ARROW_X, SP_RES_X = 52, 67
local BOX_X, BOX_Y = 93, 16          -- (the mud: up to the top, room for all 7 traits)
local BOX_W, BOX_H = W - 6 - BOX_X, 88
-- crate page
local CRATE_COLS, CRATE_ROWS = 6, 4      -- (24: one slot per kind of spore)
-- the spore storage window (where your inventory usually is)
local STORE_COLS, STORE_ROWS = 5, 6
local FILTER_X = 6 + STORE_COLS * 23 - 2 -- the filter: a column right of the storage
-- (136 wide: on the Steam Deck the game puts the machine at x 139)
local STORE_W = FILTER_X + BTN + 5
local STORE_BTN_Y = 6 + STORE_ROWS * 23 + 2
local STORE_H = STORE_BTN_Y + 18 + 5

-- real slots
local SLOT_MUD = 1
local FROGS = { -- slot, trait, needed value
  { 2, 'r', 7 }, { 3, 'r', 7 }, { 4, 'r', 7 }, { 5, 'r', 7 },
  { 6, 'u', 7 }, { 7, 'u', 1 }, { 8, 's', 7 }, { 9, 's', 1 },
}
local COMPOST = { 'bucket4', 'bucket5', 'bucket6', 'bucket7', 'bucket8', 'bucket9', 'bucket10', 'bucket11' }
local FUEL = { -- slot, item it takes (nil: any compost)
  { 10, 'bucket1' }, { 11, 'bucket3' }, { 12, nil }, { 13, 'log' }, { 14, 'spaper' },
}
local SLOT_IN = 15      -- hidden: spores shift-clicked into the machine go into storage
local PAIR0 = 15        -- pair slots are 16-21
local NSLOTS = 21
local STAGE_TIME = { 5, nil, 10, 1 } -- print, grow (5-10 s), mash, mix

local GREY = { 170, 160, 140, 1 }
local WHITE = { 255, 255, 255, 1 }
local RED = { 214, 110, 120, 1 }
local GREEN = { 123, 179, 132, 1 }


-------------------------------------------------------------------------------
-- effects, worded like the game (as in the Spore Tester)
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

-------------------------------------------------------------------------------
-- spores, pairs and what they make
-------------------------------------------------------------------------------

local function mushroomOf(spore) return (spore:gsub('spore', 'mushroom')) end
local function isSpore(item) return type(item) == 'string' and item:match('^spore%d+$') ~= nil end

local function sporeName(spore)
  local m = mushroomOf(spore)
  return (L('spore_name', '{{MUSHROOM}} Spores'):gsub('{{MUSHROOM}}', L(m .. '_name', m)))
end

-- like the Spore Printer: one spore, or two of the same, prints the plain
-- mushroom; two different print a hybrid (the first one leads)
local function rowResult(a, b)
  if a == '' then a, b = b, '' end
  if a == '' then return nil end
  if b == a then b = '' end
  return mushroomOf(a), (b ~= '' and mushroomOf(b) or '')
end

-- the rows in use, in order: { m = 'mushroom3', h = 'mushroom5' or '', row = r }
local function rowsOf(picks)
  local rows = {}
  for r = 1, 3 do
    local m, h = rowResult(picks[r * 2 - 1], picks[r * 2])
    if m then rows[#rows + 1] = { m = m, h = h, row = r } end
  end
  return rows
end

local function mudMushrooms(picks)
  local oids = {}
  for _, rw in ipairs(rowsOf(picks)) do
    oids[#oids + 1] = rw.m
    if rw.h ~= '' then oids[#oids + 1] = rw.h end
  end
  return oids
end

-- the item each stage makes for a row
local function printOf(rw) return { item = 'sprint', stats = { hp = 5, mhp = 5, mushroom1 = rw.m, mushroom2 = rw.h } } end
local function grownOf(rw)
  if rw.h ~= '' then return { item = 'h' .. rw.m .. '_' .. rw.h, stats = {} } end
  return { item = rw.m, stats = {} }
end
local function powderOf(rw) return { item = (grownOf(rw).item:gsub('mushroom', 'powder')), stats = {} } end

-- the Magic Mud, exactly as the Alchemist makes it
local function mudStats(picks)
  local rows = rowsOf(picks)
  local stats = { mushroom1 = '', mushroom2 = '', mushroom3 = '',
    mushroom1_hybrid = '', mushroom2_hybrid = '', mushroom3_hybrid = '' }
  local blend = ''
  for i, rw in ipairs(rows) do
    stats['mushroom' .. i] = rw.m
    stats['mushroom' .. i .. '_hybrid'] = rw.h
    local key = grownOf(rw).item
    if blend == '' then blend = key elseif blend ~= key then blend = 'blend' end
  end
  if blend ~= 'blend' and blend:find('hmushroom') == 1 then
    blend = (tn.util.split(blend, '([^_]+)')[1]:gsub('hmushroom', 'mushroom'))
  end
  stats.blend = blend
  return stats
end

local function itemName(it)
  local item = it.item
  if item == 'sprint' then return L('sprint_name', 'Spore Print') end
  if item:find('hmushroom') == 1 or item:find('hpowder') == 1 then
    local first = tn.util.split(item, '([^_]+)')[1]:gsub('hpowder', 'mushroom'):gsub('hmushroom', 'mushroom')
    local key = item:find('hpowder') == 1 and 'hpowder_name' or 'hmushroom_name'
    return (L(key, '{{MUSHROOM1}} Hybrid'):gsub('{{MUSHROOM1}}', L(first .. '_name', first)))
  end
  if item:find('powder') == 1 then
    local m = item:gsub('powder', 'mushroom')
    return (L('powder_name', '{{MUSHROOM}} Powder'):gsub('{{MUSHROOM}}', L(m .. '_name', m)))
  end
  return L(item .. '_name', item)
end


local function maxStack() return game.g.slot_max or 999 end

-------------------------------------------------------------------------------
-- dictionary + text
-------------------------------------------------------------------------------

local function addToMachines(oid)
  local def = game.g.dictionary[oid]
  if def == nil then return end
  def.machines = def.machines or {}
  for m = 1, #def.machines do
    if def.machines[m] == OID then return end
  end
  table.insert(def.machines, OID)
end

local HELP = {
  main = {
    { { 6, 16, 20, 66, 3, 'green' }, 'Spores, Frogs and Fuel: open each one to fill it' },
    { { PAIR_X[1], 16, 43, 66, 2, 'blue' }, 'Spore pairs (up to 3)' },
    { { COL_X[1], 16, COL_X[3] + 20 - COL_X[1], 66, 4, 'orange' }, 'Prints, Mushrooms and Powders, made while crafting' },
    { { MUD_X, MUD_Y, 20, 20, 5, 'red' }, 'Magic Mud Output' },
  },
  spores = {
    { { SP_PAIR_X[1], SP_ROW_Y[1], 43, 66, 2, 'blue' }, 'Spore pairs: each craft uses 1 from every slot' },
    { { SP_RES_X, SP_ROW_Y[1], 20, 66, 4, 'orange' }, 'The mushroom each pair makes' },
    { { BOX_X, BOX_Y, BOX_W, BOX_H, 5, 'red' }, 'The Magic Mud they make' },
  },
  frogs = {
    { { 6, ROW_Y[1], 89, 20, 2, 'blue' }, '4 max Ribbit frogs' },
    { { 6, ROW_Y[2], 89, 20, 4, 'orange' }, 'Max + min Umbrage and Saturation frogs' },
  },
  fuel = {
    { { 6, ROW_Y[1], 66, 43, 3, 'green' }, '1 of each is used up per craft' },
  },
  crate = {
    { { 6, 16, CRATE_COLS * 23 - 3, CRATE_ROWS * 23 - 3, 3, 'green' }, 'Spore storage (any amount)' },
  },
}

local function setHelp(view)
  local list = HELP[view] or HELP.main
  local def = game.g.dictionary[OID]
  if def.menu.help_view == view then return end
  def.menu.help_view = view
  def.menu.help = {}
  for i, h in ipairs(list) do
    def.menu.help[i] = h[1]
    game.g.locale[OID .. '_help' .. i] = h[2]
  end
end

local PART_INFO = {
  { LASER, 'Laser Jet', 'Three Spore Printers bolted together. A part for the Croakwork Contraption.', { { 'printer', 3 } } },
  { GARDEN, 'Small Garden', 'Three Spore Cultivators in one tray. A part for the Croakwork Contraption.', { { 'scultivator', 3 } } },
  { STOMPER, 'Stomper', 'Three Mashers made into one big press. A part for the Croakwork Contraption.', { { 'masher', 3 } } },
  { CROAK, 'Croakwork Contraption', 'A Laser Jet, Small Garden and Stomper in one. Add an Alchemist to make a Spore-O-Matic.',
    { { LASER, 1 }, { GARDEN, 1 }, { STOMPER, 1 } } },
}
local MACHINE_CRAFT = { { CROAK, 1 }, { 'alchemist', 1 } }

local function recipe(craft)
  local r = { 1 }
  for i = 1, 3 do r[i + 1] = craft[i] and { craft[i][1], craft[i][2] } or { '', 0 } end
  return r
end

local function define()
  local slots = { { MUD_X, MUD_Y, 2, nil, 3 } }
  for i, f in ipairs(FROGS) do
    slots[f[1]] = { 6 + ((i - 1) % 4) * 23, i <= 4 and ROW_Y[1] or ROW_Y[2], 8, { 'frog' }, nil, 'trait_' .. f[2], f[3] == 7 and 'max' or 'min' }
  end
  for i, f in ipairs(FUEL) do -- (2 rows: 3 + 2)
    slots[f[1]] = { 6 + ((i - 1) % 3) * 23, i <= 3 and ROW_Y[1] or ROW_Y[2], 1, f[2] and { f[2] } or COMPOST }
  end
  slots[SLOT_IN] = { 6, 16, 1, { 'sporex' } }
  for p = 1, 6 do
    slots[PAIR0 + p] = { SP_PAIR_X[2 - p % 2], SP_ROW_Y[math.ceil(p / 2)], 1, { 'sporex' } }
  end

  game.g.dictionary[OID] = {
    oid = OID,
    category = 'mushrooms',
    tools = { 'mouse', 'hammer' },
    hp = { 2, 2 },
    depth = 32,
    placeable = OID,
    placement = { -16, -16 },
    ground = { 'grass', 'floor', 'inside', 'water', 'mud' },
    dynamic = true,
    menu = {
      w = MAIN_W, h = VIEW_H.main, type = 'sp_menu13', croak = true,
      slots = slots,
      help = {},
    },
    antifreeze = true,
    recipe = recipe(MACHINE_CRAFT),
  }
  for _, p in ipairs(PART_INFO) do
    game.g.dictionary[p[1]] = { oid = p[1], category = 'mushrooms', tools = {}, recipe = recipe(p[4]) }
  end
  local Lc = game.g.locale
  Lc[OID .. '_name'] = 'Spore-O-Matic'
  Lc[OID .. '_tooltip'] = 'Turns spore pairs into Magic Mud: it prints, grows, mashes and mixes them for you.'
  for _, p in ipairs(PART_INFO) do
    Lc[p[1] .. '_name'] = p[2]
    Lc[p[1] .. '_tooltip'] = p[3]
  end
  Lc.tt_som_craft = 'Craft'
  Lc.tt_som_back = 'Back'
  Lc.tt_som_clear = 'Clear'
  Lc.tt_som_crate = 'Crate'
  setHelp('main')
  for n = 1, 24 do addToMachines('spore' .. n) end
  for _, c in ipairs(COMPOST) do addToMachines(c) end
  for _, o in ipairs({ 'bucket1', 'bucket3', 'log', 'spaper' }) do addToMachines(o) end
end

-------------------------------------------------------------------------------
-- pairs + what's missing
-------------------------------------------------------------------------------

local function pairSlot(obj, p) return obj.menu.slots[PAIR0 + p] end

local function pairPicks(obj)
  local picks = {}
  for p = 1, 6 do
    local it = pairSlot(obj, p).props.item
    picks[p] = isSpore(it) and it or ''
  end
  return picks
end

local function nextEmptyPair(obj)
  for p = 1, 6 do
    if pairSlot(obj, p).props.item == '' then return pairSlot(obj, p), p end
  end
end

local function frogOk(obj, f)
  local s = obj.menu.slots[f[1]]
  return s.props.item == 'frog' and type(s.props.stats) == 'table' and s.props.stats[f[2]] == f[3]
end

local function frogProblem(obj)
  local r = 0
  for i = 1, 4 do if frogOk(obj, FROGS[i]) then r = r + 1 end end
  if r < 4 then return 'Needs 4 max ' .. L('label_trait_r', 'Ribbit') .. ' frogs (' .. r .. ' in)' end
  for i = 5, 8 do
    local f = FROGS[i]
    if not frogOk(obj, f) then
      return 'Needs a ' .. (f[3] == 7 and 'max' or 'min') .. ' ' .. L('label_trait_' .. f[2], f[2]) .. ' frog'
    end
  end
end

local function fuelName(f) return f[2] and L(f[2] .. '_name', f[2]) or 'Compost' end

local function fuelProblem(obj)
  for _, f in ipairs(FUEL) do
    if obj.menu.slots[f[1]].props.item == '' then return 'Needs ' .. fuelName(f) end
  end
end

local function sporeProblem(obj)
  if #rowsOf(pairPicks(obj)) == 0 then return 'Put spores in the pairs first' end
end

local function outputProblem(obj)
  if obj.menu.slots[SLOT_MUD].props.item ~= '' then return 'Take out the Magic Mud first' end
end

local function problem(obj)
  return sporeProblem(obj) or outputProblem(obj) or frogProblem(obj) or fuelProblem(obj)
end

-------------------------------------------------------------------------------
-- drawing helpers
-------------------------------------------------------------------------------

local function textW(label)
  local ok, w = pcall(function() return tn.internals.font_char_active:getWidth(label) - 1 end)
  if ok then return w end
  return #label * 5
end

local function text(s, x, y, col) tn.draw.text(s, x, y - 3, col or WHITE) end

local function frame(x, y, w, h, col)
  love.graphics.setColor(col[1] / 255, col[2] / 255, col[3] / 255, 1)
  love.graphics.rectangle('fill', x, y - 1, w, 1)
  love.graphics.rectangle('fill', x, y + h, w, 1)
  love.graphics.rectangle('fill', x - 1, y, 1, h)
  love.graphics.rectangle('fill', x + w, y, 1, h)
  love.graphics.setColor(1, 1, 1, 1)
end

local function focus(ui, sx, sy, w, h)
  if not (game.g.gamepad and game.g.highlighted_ui == ui) then return end
  if w == 20 and h == 20 then
    tn.draw.sprite('sp_gp_slothl', 1, sx + 1, sy + 1)
  else
    frame(sx, sy, w, h, { 255, 255, 255 })
  end
end

local function drawFake(it, sx, sy, alpha, count)
  if it == nil then return end
  if alpha then tn.draw.alpha(alpha) end
  pcall(game.ui.drawItem, { props = { item = it.item, count = count or 0, stats = it.stats or {}, type = 'display' } }, sx, sy, 'slot')
  tn.draw.alpha(1)
end

-- a little brass cog for the corner of the page buttons
local COG = { '.#.#.', '#####', '##.##', '#####', '.#.#.' }
local function drawCog(x, y)
  for pass = 1, 2 do
    if pass == 1 then love.graphics.setColor(32 / 255, 48 / 255, 54 / 255, 1)
    else love.graphics.setColor(200 / 255, 165 / 255, 100 / 255, 1) end
    local o = pass == 1 and 1 or 0
    for yy, row in ipairs(COG) do
      for xx = 1, 5 do
        if row:sub(xx, xx) == '#' then love.graphics.rectangle('fill', x + xx - 1 + o, y + yy - 1 + o, 1, 1) end
      end
    end
  end
  love.graphics.setColor(1, 1, 1, 1)
end

local function playSound(name) pcall(function() game.g.audio:call('play', name) end) end

-------------------------------------------------------------------------------
-- the machine
-------------------------------------------------------------------------------

local Som = {}

local function tag(ui, view)
  ui.som_view = view
  return ui
end

local function playerMenu()
  local p = game.g.player.menu
  if game.g.steamdeck and game.g.player.minimenu and game.g.player.minimenu.is_open then p = game.g.player.minimenu end
  return p
end

local function isShift()
  if game.g.input:held('SHIFT') then return true end
  return game.g.gamepad and game.g.joystick ~= nil and game.g.joystick:isGamepadDown('x') == true
end

-- the storage slots (in the spore window, or on the crate page) show the
-- stored spores, one pile per kind; whatever happens to them is written back
local function storeList(obj, which) return which == 'left' and obj.som_left or obj.som_crate end

-- (the spore window only shows the spores that match the filter: the rest
-- are kept aside in som_aside, and added back when the storage is read)
function Som.fill(obj, which)
  local list = storeList(obj, which)
  local f = obj.props.filter
  obj.som_filling = true
  obj.som_aside = obj.som_aside or {}
  local aside = {}
  obj.som_aside[which] = aside
  -- spores whose whole pile is in the pair slots still show (greyed out, in
  -- an empty slot), so you can see you have them
  local paired = {}
  if which == 'left' then
    for p = 1, 6 do
      local it = pairSlot(obj, p).props.item
      if isSpore(it) then paired[it] = true end
    end
  end
  local i = 1
  for n = 1, 99 do
    local sp = 'spore' .. n
    local c = obj.props.stock[sp]
    if c and c > 0 then
      if (which == 'left' and not matches(mushroomOf(sp), f)) or list[i] == nil then
        aside[sp] = c
      else
        list[i]:call('set', sp, c, {})
        list[i].som_ghost = nil
        i = i + 1
      end
    elseif paired[sp] and list[i] and matches(mushroomOf(sp), f) then
      if list[i].props.item ~= '' then list[i]:call('clear') end
      list[i].som_ghost = sp
      i = i + 1
    end
  end
  for j = i, #list do
    if list[j].props.item ~= '' then list[j]:call('clear') end
    list[j].som_ghost = nil
  end
  obj.som_filling = false
end

local function readStore(obj, which)
  local stock = {}
  for sp, c in pairs(obj.som_aside and obj.som_aside[which] or {}) do stock[sp] = c end
  for _, s in ipairs(storeList(obj, which)) do
    if isSpore(s.props.item) and s.props.count > 0 then stock[s.props.item] = (stock[s.props.item] or 0) + s.props.count end
  end
  obj.props.stock = stock
end

-- spores came in or went out some other way: show it
local function refreshStores(obj)
  if obj.som_leftmenu and obj.som_leftmenu.is_open then Som.fill(obj, 'left') end
  if obj.props.view == 'crate' then Som.fill(obj, 'crate') end
end

local function toStock(obj, sp, n)
  if not isSpore(sp) or n <= 0 then return end
  obj.props.stock[sp] = (obj.props.stock[sp] or 0) + n
end

-- the spores in your hand go back into storage (leaving the spores page)
local function handToStock(obj)
  local hand = game.g.hand
  if hand and isSpore(hand.props.item) and hand.props.count > 0 then
    toStock(obj, hand.props.item, hand.props.count)
    hand:call('clear')
    refreshStores(obj)
    return true
  end
end

-- your inventory makes way for the spore window while the spores page is
-- open. The game's own close is used, so on the Steam Deck your bag is
-- copied back properly; the hotbar is put away too.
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

local function restoreInventory(obj)
  local h = S.hidden
  S.hidden = nil
  if h == nil or game.g.paused or game.g.game_state ~= 'GAME' then return end -- (unpausing reopens them)
  local p = game.g.player
  if h.bar and not p.menu.is_open then p.menu:open() end
  if h.bag and not p.props.open and obj and not obj.destroyed and obj.menu.is_open then p:call('openInventory') end
end

local function placeLeft(obj)
  local m = obj.som_leftmenu
  if game.g.steamdeck then
    m:relative(2, math.floor((game.g.game_height - STORE_H) / 2))
  else
    m.is_relative = false
    local x = obj.menu.x - STORE_W - 15 -- (clear of the machine's side buttons)
    if x < tn.internals.view.draw_x + 2 then x = obj.menu.x + obj.menu.w + 4 end -- (no room on the left)
    if m.x ~= x or m.y ~= obj.menu.y then m:move(x, obj.menu.y) end
  end
end

-- Steam Deck: the game puts the machine's window at a spot in the world, next
-- to the screen-fixed inventory. If the camera was still gliding when it
-- opened, the window slides under the spore window or the bag, so keep it
-- at the same spot on screen while those are next to it.
local function pinMachine(obj)
  local m, cam = obj.menu, game.g.camera
  if cam == nil then return end
  if obj.som_pin_y == nil then obj.som_pin_y = m.y - cam.y end
  local x = math.floor(cam.x + 124 + 15)
  local y = math.floor(cam.y + obj.som_pin_y)
  if m.x ~= x or m.y ~= y then m:move(x, y) end
end

local function enterPicker(obj)
  obj.som_pin_y = nil
  S.picker = obj
  hideInventory()
  Som.fill(obj, 'left')
  placeLeft(obj)
  obj.som_leftmenu:open()
end

local function leavePicker(obj)
  handToStock(obj)
  if obj.som_leftmenu and obj.som_leftmenu.is_open then obj.som_leftmenu:close() end
  if S.picker == obj then
    S.picker = nil
    restoreInventory(obj)
  end
end

local function focusOn(ui)
  if ui == nil then return end
  game.g.highlighted_ui = ui
  game.g.highlighted_menu = ui:getMenu()
  tn.highlighted.ui = ui.id
end

local function usable(ui)
  if not ui or ui.visible == false then return false end
  local m = ui.getMenu and ui:getMenu()
  return m ~= nil and m.is_open
end

function Som.setView(obj, view, quiet)
  local from = obj.props.view
  -- remember where you were, so Back comes back to the same button
  obj.som_last = obj.som_last or {}
  local hl = game.g.highlighted_ui
  if hl and (hl.menu_id == obj.menu.id or (obj.som_leftmenu and hl.menu_id == obj.som_leftmenu.id)) then obj.som_last[from] = hl end
  local going_back = view == 'main' or (from == 'crate' and view == 'spores')
  if from == 'spores' and view ~= 'spores' then leavePicker(obj) end
  if from == 'crate' and view ~= 'crate' then handToStock(obj) end
  obj.props.view = view
  for _, u in ipairs(obj.menu.ui) do
    if u.som_view then u.visible = (u.som_view == view) end
  end
  obj.menu:resize(view == 'main' and MAIN_W or W, VIEW_H[view])
  S.view_obj = view ~= 'main' and obj or nil
  if view == 'spores' and obj.menu.is_open then enterPicker(obj) end
  if view == 'crate' then
    Som.fill(obj, 'crate')
    if not game.g.player.props.open then pcall(function() game.g.player:call('openInventory') end) end
    pcall(game.ui.setTarget, obj.menu)
  end
  if game.g.gamepad and obj.menu.is_open and not quiet then
    local to = going_back and obj.som_last[view]
    focusOn(usable(to) and to or obj.som_first[view])
  end
  if not quiet then playSound('click') end
end

-- storage + pair slots: the game's own slot controls, plus:
--  * X / shift click on stored spores: the pile goes to the next empty pair
--    slot (spore window) or into your bag (crate page)
--  * X / shift click on a pair slot: the pile goes back into storage
--  * piles in storage can be bigger than 999 (you pick up 999 at most)
local function wrapStoreSlot(obj, s)
  local orig = s.scripts.click
  s.scripts.click = function(self, btn, ...)
    local hand = game.g.hand
    if isShift() then
      local sp, c = self.props.item, self.props.count
      if sp == '' then return end
      local n = math.min(c, maxStack())
      if self.som_store == 'left' then
        local t = nextEmptyPair(obj)
        if t == nil then return end
        t:call('set', sp, n, {})
      else
        local left = game.ui.addSlot({ props = { item = sp, count = n, stats = {} } }, playerMenu(), nil, true)
        n = n - (tonumber(left) or 0)
        if n <= 0 then return end
      end
      if c - n > 0 then self:call('set', sp, c - n, {}) else self:call('clear') end
      playSound('click')
      return
    end
    if btn == 1 or btn == 'left' then
      if hand.props.item == '' and self.props.count > maxStack() then
        local sp, c = self.props.item, self.props.count
        hand:call('set', sp, maxStack(), {})
        self:call('set', sp, c - maxStack(), {})
        playSound('click')
        return
      end
      if hand.props.item ~= '' and hand.props.item == self.props.item then
        self:call('set', self.props.item, self.props.count + hand.props.count, {})
        hand:call('clear')
        playSound('click')
        return
      end
    end
    return orig(self, btn, ...)
  end
end

local function wrapPairSlot(obj, s)
  local orig = s.scripts.click
  s.scripts.click = function(self, btn, ...)
    if isShift() then
      if self.props.item == '' then return end
      toStock(obj, self.props.item, self.props.count)
      self:call('clear')
      refreshStores(obj)
      playSound('click')
      return
    end
    return orig(self, btn, ...)
  end
end

-- an arrow drawn pixel by pixel (no box round it): dark croak green, filling
-- up light from the left as the stage goes; 13 px, or (short) 8 px
local ARROW = { dark = { 45 / 255, 77 / 255, 75 / 255 }, fill = { 233 / 255, 230 / 255, 226 / 255 } }
local function drawArrow(x, y, frac, short)
  local w = short and 8 or 13
  local hx = w - 5
  local fill = math.floor(w * math.max(0, math.min(frac or 0, 1)) + 0.5)
  local rows = { { hx, hx }, { hx, hx + 1 }, { hx, hx + 2 }, { 1, w - 2 }, { 1, w - 2 }, { hx, hx + 2 }, { hx, hx + 1 }, { hx, hx } }
  for r, run in ipairs(rows) do
    local a, b = run[1], run[2]
    love.graphics.setColor(ARROW.dark[1], ARROW.dark[2], ARROW.dark[3], 1)
    love.graphics.rectangle('fill', x + a, y + r, b - a + 1, 1)
    local fb = math.min(b, fill - 1)
    if fb >= a then
      love.graphics.setColor(ARROW.fill[1], ARROW.fill[2], ARROW.fill[3], 1)
      love.graphics.rectangle('fill', x + a, y + r, fb - a + 1, 1)
    end
  end
  love.graphics.setColor(1, 1, 1, 1)
end

-- "click here": a red ! on a yellow dot, on the button that needs you
local BADGE = { col = { O = { 31, 38, 37 }, Y = { 250, 210, 70 }, R = { 214, 50, 50 } },
  '...OOOO...',
  '.OOYYYYOO.',
  '.OYYRRYYO.',
  'OYYYRRYYYO',
  'OYYYRRYYYO',
  'OYYYRRYYYO',
  'OYYYYYYYYO',
  '.OYYRRYYO.',
  '.OOYYYYOO.',
  '...OOOO...',
}
local function badge(x, y)
  for r, row in ipairs(BADGE) do
    for c = 1, #row do
      local col = BADGE.col[row:sub(c, c)]
      if col then
        love.graphics.setColor(col[1] / 255, col[2] / 255, col[3] / 255, 1)
        love.graphics.rectangle('fill', x + c - 1, y + r - 1, 1, 1)
      end
    end
  end
  love.graphics.setColor(1, 1, 1, 1)
end

-- main page ------------------------------------------------------------------

-- buttons: the game's green button, darker, with our own highlight ring
-- (the game's ring would be darkened too)
local GBTN = {
  frame = 6,                              -- sp_button: croak green
  tint = 0.72,
  side = { 31 / 255, 54 / 255, 50 / 255 },    -- the raised side of the page buttons
  outline = { 32 / 255, 48 / 255, 54 / 255 },
}

local function ring(x, y, w, h)
  local lg = love.graphics
  lg.setColor(1, 1, 1, 1)
  lg.rectangle('fill', x + 2, y, w - 4, 1)
  lg.rectangle('fill', x + 2, y + h - 1, w - 4, 1)
  lg.rectangle('fill', x, y + 2, 1, h - 4)
  lg.rectangle('fill', x + w - 1, y + 2, 1, h - 4)
  for _, c in ipairs({ { 1, 1 }, { w - 2, 1 }, { 1, h - 2 }, { w - 2, h - 2 } }) do
    lg.rectangle('fill', x + c[1], y + c[2], 1, 1)
  end
end

-- (the slice is width + 6 by height + 6: a clear edge, then the outline)
local function drawButton(self, x, y, alpha, extra_h)
  local sl = self.props.slice
  alpha = alpha or 1
  love.graphics.setColor(GBTN.tint, GBTN.tint, GBTN.tint, alpha)
  tn.draw.slice('sp_button', GBTN.frame, x, y, sl.width, sl.height)
  love.graphics.setColor(1, 1, 1, alpha)
  if game.g.highlighted_ui == self then ring(x, y, sl.width + 6, sl.height + 6 + (extra_h or 0)) end
  local lab = self.props.label and game.g.locale and game.g.locale[self.props.label]
  if lab then
    -- centred between the outlines (x + 1 and x + width + 5), to the pixel
    local tx = x + 2 + math.floor((sl.width + 3 - textW(lab)) / 2)
    tn.draw.text(lab, tx, y + math.floor(self.height / 2) - 6, { 255, 255, 255, alpha })
  end
  love.graphics.setColor(1, 1, 1, 1)
end

-- which page button needs you next (for the ! on it)
local function needsYou(obj, view)
  local busy = obj.props.job ~= nil
  if view == 'spores' then return not busy and sporeProblem(obj) ~= nil end
  if view == 'frogs' then return frogProblem(obj) ~= nil end
  if view == 'fuel' then return not busy and fuelProblem(obj) ~= nil end
  if view == 'mud' then return outputProblem(obj) ~= nil and (not busy or obj.props.paused) end
  return false
end

local function makeViewButton(obj, y, view)
  local ui = game.class.ui_button:new(6, y, 'sp_button', obj.menu, 'som_view', nil,
    { sprite_id = 'sp_button', sprite_frame = GBTN.frame, width = 15, height = 15 })
  tag(ui, 'main')
  ui.scripts.click = function(self, btn)
    if btn == 2 or btn == 3 then return end
    Som.setView(obj, view)
  end
  ui.scripts.draw = function(self, x, y)
    -- raised: a 3 px side under the button (drawn first: the button sits on it)
    local lg = love.graphics
    lg.setColor(GBTN.outline[1], GBTN.outline[2], GBTN.outline[3], 1)
    lg.rectangle('fill', x + 1, y + 18, 1, 4)
    lg.rectangle('fill', x + 19, y + 18, 1, 4)
    lg.rectangle('fill', x + 2, y + 22, 17, 1)
    lg.setColor(GBTN.side[1], GBTN.side[2], GBTN.side[3], 1)
    lg.rectangle('fill', x + 2, y + 19, 17, 3)
    drawButton(self, x, y, 1, 3) -- (the ring goes round the side too)
    if view == 'spores' then
      local sp = 'spore1'
      for n = 1, 99 do if (obj.props.stock['spore' .. n] or 0) > 0 then sp = 'spore' .. n break end end
      tn.draw.sprite('sp_' .. sp .. '_item', 1, x + 2, y + 2)
    elseif view == 'frogs' then
      tn.draw.sprite('sp_frog1a_item', 1, x + 2, y + 2)
    else
      tn.draw.sprite('sp_bucket3_item', 1, x + 2, y + 2)
    end
    drawCog(x + 14, y + 14)
  end
  ui.scripts.tooltip = function()
    if view == 'spores' then
      local n = 0
      for _, c in pairs(obj.props.stock) do n = n + c end
      return { title = 'Spores', desc = n .. ' stored. Fill up to 3 pairs to craft with.', key = 'v' .. n }
    elseif view == 'frogs' then
      local bad = frogProblem(obj)
      return { title = 'Frogs', desc = bad or 'All 8 frogs are in.', key = 'f' .. (bad or '') }
    end
    local bad = fuelProblem(obj)
    return { title = 'Fuel', desc = (bad and (bad .. '. ') or '') .. 'Each craft uses 1 Bucket, 1 Bucket Of Mud, 1 Compost, 1 log and 1 Spore Paper.', key = 'u' .. (bad or '') }
  end
  if view == 'spores' then obj.som_first.main = ui end
end

local function makePairDisplay(obj, p)
  local r = math.ceil(p / 2)
  local ui = tag(tn.class.ui:new(PAIR_X[2 - p % 2], ROW_Y[r], 'sp_menu_slot', obj.menu, 'som_pairview'), 'main')
  ui.sprite_frame = 21
  ui.scripts.click = function(self, btn)
    if btn == 2 or btn == 3 then return end
    Som.setView(obj, 'spores')
  end
  ui.scripts.draw = function(self)
    local sx, sy = self:drawself()
    local s = pairSlot(obj, p)
    if isSpore(s.props.item) then drawFake({ item = s.props.item }, sx, sy, nil, s.props.count) end
    focus(self, sx, sy, 20, 20)
  end
  ui.scripts.tooltip = function()
    local sp = pairSlot(obj, p).props.item
    if sp == '' then return { title = 'Empty', desc = 'Open Spores to fill the pairs.', key = 'pe' .. p } end
    return { title = sporeName(sp), desc = 'Open Spores to change the pairs.', mushrooms = { mushroomOf(sp) }, key = 'pv' .. p .. sp }
  end
end

-- what each stage makes, shown faded until it's made
local STAGE_NAME = { 'Printing', 'Growing', 'Mashing', 'Mixing' }
local MAKERS = { printOf, grownOf, powderOf }

local function rowAt(obj, r)
  local rows = obj.props.job and obj.props.job.rows or rowsOf(pairPicks(obj))
  for _, rw in ipairs(rows) do if rw.row == r then return rw end end
end

local function makeColumn(obj, k, r)
  local ui = tag(tn.class.ui:new(COL_X[k], ROW_Y[r], 'sp_menu_slot', obj.menu, 'som_col'), 'main')
  ui.sprite_frame = 23
  ui.scripts.draw = function(self)
    local sx, sy = self:drawself()
    local rw = rowAt(obj, r)
    if rw then
      local done = obj.props.job and obj.props.job.stage > k
      drawFake(MAKERS[k](rw), sx, sy, (not done) and 0.35 or nil)
    end
    focus(self, sx, sy, 20, 20)
  end
  ui.scripts.tooltip = function()
    local rw = rowAt(obj, r)
    local what = ({ 'Prints', 'Mushrooms', 'Powders' })[k]
    if rw == nil then return { title = what, desc = 'Fill this pair to see what it makes.', key = 'c' .. k .. r } end
    local it = MAKERS[k](rw)
    local ms = { rw.m }
    if rw.h ~= '' then ms[2] = rw.h end
    return { title = itemName(it), desc = 'Made while crafting, and used up straight away.', mushrooms = ms, key = 'c' .. k .. r .. it.item }
  end
end

-- Craft takes the spores (1 from every filled pair slot) and the fuel
-- straight away; what's in the slots after that doesn't change this craft
function Som.craft(obj)
  if obj.props.job then return end
  if problem(obj) then return end
  local picks = pairPicks(obj)
  local job = { stage = 1, t = 0, need = STAGE_TIME[1], rows = rowsOf(picks), mud = mudStats(picks) }
  for p = 1, 6 do
    local s = pairSlot(obj, p)
    if s.props.item ~= '' then s:call('decr') end
  end
  for _, f in ipairs(FUEL) do obj.menu.slots[f[1]]:call('decr') end
  obj.props.job = job
  obj.props.paused = false
  playSound('click')
  obj:alarm(100, 0.1)
end

local function makeCraft(obj)
  local ui = game.class.ui_button:new(CRAFT_X, CRAFT_Y, 'sp_button', obj.menu, 'som_craft', 'tt_som_craft',
    { sprite_id = 'sp_button', sprite_frame = GBTN.frame, width = 41, height = 13 })
  tag(ui, 'main')
  ui.scripts.click = function(self, btn)
    if btn == 2 or btn == 3 then return end
    if self.props.valid then Som.craft(obj) end
  end
  -- faded while it can't craft (busy, or something's missing)
  ui.scripts.draw = function(self, x, y) drawButton(self, x, y, self.props.valid and 1 or 0.45) end
  ui.scripts.tooltip = function()
    local job = obj.props.job
    if job then
      if obj.props.paused then return { title = 'Paused', desc = obj.props.pause_msg or 'Paused', key = 'pz' .. (obj.props.pause_msg or '') } end
      local left = math.max(0, math.ceil(job.need - job.t))
      return { title = 'Crafting', desc = (STAGE_NAME[job.stage] or 'Making') .. ' 1 Magic Mud: ' .. left .. 's left.', key = 'busy' .. job.stage .. left }
    end
    local bad = problem(obj)
    return { title = 'Craft', desc = bad or 'Make 1 Magic Mud: uses 1 spore from every filled pair slot, and the fuel.', key = 'cr' .. (bad or '') }
  end
  obj.menu.props.som_craft = ui
end

-- spores page ------------------------------------------------------------------

local function makeFilterButton(obj, y, kind, value)
  local ui = tag(tn.class.ui:new(FILTER_X, y, 'sp_tt_som_btn', obj.som_leftmenu, 'som_filter'), 'left')
  ui.scripts.click = function(self, btn)
    if btn == 2 or btn == 3 then return end
    local f = obj.props.filter
    if kind == 'trait' then
      if f.trait == value then f.trait = nil else f.trait = value end
    else
      if f.mode == value then f.mode = nil else f.mode = value end
    end
    Som.fill(obj, 'left')
    playSound('click')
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
      color = WHITE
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

local function makeResult(obj, r)
  local ui = tag(tn.class.ui:new(SP_RES_X, SP_ROW_Y[r], 'sp_menu_slot', obj.menu, 'som_result'), 'spores')
  ui.sprite_frame = 23
  ui.scripts.draw = function(self)
    local sx, sy = self:drawself()
    focus(self, sx, sy, 20, 20)
    local picks = pairPicks(obj)
    local m, h = rowResult(picks[r * 2 - 1], picks[r * 2])
    if m then drawFake(grownOf({ m = m, h = h }), sx, sy) end
  end
  ui.scripts.tooltip = function()
    local picks = pairPicks(obj)
    local m, h = rowResult(picks[r * 2 - 1], picks[r * 2])
    if m == nil then return { title = 'Nothing yet', desc = 'Put spores in one or both slots of this pair.', key = 'r' .. r } end
    local name = L(m .. '_name', m)
    if h ~= '' then
      return { title = (L('hmushroom_name', '{{MUSHROOM1}} Hybrid'):gsub('{{MUSHROOM1}}', name)),
        desc = name .. ' + ' .. L(h .. '_name', h), extra = hybridLines({ m, h }), key = 'r' .. r .. m .. h }
    end
    return { title = name, desc = 'One kind of spore makes the plain mushroom.', mushrooms = { m }, key = 'r' .. r .. m }
  end
end

local function makeMudBox(obj)
  local ui = tag(tn.class.ui:new(BOX_X, BOX_Y, 'sp_tt_som_btn', obj.menu, 'som_mud'), 'spores')
  ui.width, ui.height = BOX_W - 1, BOX_H - 1
  if ui.bbox then ui.bbox.r, ui.bbox.b, ui.bbox.w, ui.bbox.h = BOX_W - 1, BOX_H - 1, BOX_W - 1, BOX_H - 1 end
  ui.scripts.draw = function(self)
    local sx, sy = math.floor(self.x - game.g.camera.draw_x), math.floor(self.y - game.g.camera.draw_y)
    focus(self, sx, sy, BOX_W, BOX_H)
  end
  ui.scripts.tooltip = function()
    local oids = mudMushrooms(pairPicks(obj))
    local title = L('magicmud_name', 'Magic Mud')
    if #oids == 0 then return { title = title, desc = 'Fill the pairs to see the mud they make.', key = 'mud' } end
    return { title = title, desc = 'What crafting these makes.', mushrooms = oids, key = 'mud' .. table.concat(oids, ',') }
  end
end

local function makeTextButton(menu, x, y, view, labelKey, onClick, tip, w)
  local ui = game.class.ui_button:new(x, y, 'sp_button', menu, 'som_btn', labelKey,
    { sprite_id = 'sp_button', sprite_frame = GBTN.frame, width = w or 25, height = 7 })
  tag(ui, view)
  ui.scripts.draw = function(self, x, y) drawButton(self, x, y) end
  ui.scripts.click = function(self, btn)
    if btn == 2 or btn == 3 then return end
    onClick()
  end
  ui.scripts.tooltip = function() return tip() end
  return ui
end

-- the spore window -------------------------------------------------------------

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

local function makeLeftWindow(obj)
  local lm = tn.class.menu:new(0, 0, STORE_W, STORE_H, 'sp_menu17', true, false, 'tt_som_store')
  lm.inst = obj
  lm.slots = {}
  lm.draw = plainMenuDraw
  obj.som_leftmenu = lm
  obj.som_left = {}
  for i = 1, STORE_COLS * STORE_ROWS do
    local s = game.class.slot:new(6 + ((i - 1) % STORE_COLS) * 23, 6 + math.floor((i - 1) / STORE_COLS) * 23, lm,
      { frame = 3, type = 'input', index = 100 + i, allowed = { 'sporex' } })
    s.som_store, s.som_view = 'left', 'left'
    wrapStoreSlot(obj, s)
    local orig = s.scripts.draw
    s.scripts.draw = function(self, ...)
      local r = orig and orig(self, ...)
      -- all of this spore is in the pair slots: show it greyed out
      if self.som_ghost and self.props.item == '' and self.visible ~= false then
        local sx, sy = math.floor(self.x - game.g.camera.draw_x), math.floor(self.y - game.g.camera.draw_y)
        drawFake({ item = self.som_ghost }, sx, sy, 0.35)
      end
      return r
    end
    table.insert(obj.som_left, s)
  end
  local crate = makeTextButton(lm, 6, STORE_BTN_Y, 'left', 'tt_som_crate', function() Som.setView(obj, 'crate') end,
    function() return { title = 'Crate', desc = 'Open the spore storage like a crate, next to your inventory, to put spores in or take them out.' } end,
    STORE_W - 17)
  crate.som_view = 'left'
  obj.som_first.spores = obj.som_left[1]
  -- the filter, down the right: traits, then effects
  for i, t in ipairs(TRAITS) do makeFilterButton(obj, 6 + (i - 1) * 13, 'trait', t) end
  for i, m in ipairs(MODES) do makeFilterButton(obj, 6 + 7 * 13 + 2 + (i - 1) * 13, 'mode', m) end
end

-- menu drawing -----------------------------------------------------------------

local DOTS = { { 8, 8 }, { 11, 7 }, { 10, 9 } }
local function drawMud(stats, x, y)
  tn.draw.sprite('sp_magicmud_item', 1, x, y)
  if stats.mushroom1 == '' then return end
  if stats.blend ~= 'blend' and tn.internals.sprites['sp_magicmud_' .. stats.blend] then
    tn.draw.sprite('sp_magicmud_' .. stats.blend, 1, x, y)
    return
  end
  for i = 1, 3 do
    local m = stats['mushroom' .. i]
    if m ~= '' and game.g.colors[m] then
      tn.draw.color(game.g.colors[m][2])
      tn.draw.sprite('sp_pixel', 1, x - 2 + DOTS[i][1], y - 2 + DOTS[i][2])
      tn.draw.color()
    end
  end
end

local function stageFrac(obj, k)
  local job = obj.props.job
  if not job then return 0 end
  if job.stage > k then return 1 end
  if job.stage == k then return job.t / job.need end
  return 0
end

local function mdraw(menu, mx, my, bg)
  local obj = menu.inst
  if obj == nil then return end
  local view = obj.props.view or 'main'
  if bg == true then
    if obj.props.help then setHelp(view) end
    if view == 'main' then
      local craft = menu.props.som_craft
      if craft then craft.props.valid = (obj.props.job == nil) and problem(obj) == nil end
      local any = false
      for r = 1, 3 do
        if rowAt(obj, r) then
          any = true
          for k = 1, 3 do drawArrow(mx + ARROW_X[k], my + ROW_Y[r] + 5, stageFrac(obj, k), true) end
        end
      end
      if any then drawArrow(mx + ARROW_X[4], my + MUD_Y + 5, stageFrac(obj, 4), true) end
    elseif view == 'spores' then
      local picks = pairPicks(obj)
      for r = 1, 3 do
        drawArrow(mx + SP_ARROW_X, my + SP_ROW_Y[r] + 5, rowResult(picks[r * 2 - 1], picks[r * 2]) and 1 or 0)
      end
      tn.draw.slice('sp_tooltip', 1, mx + BOX_X, my + BOX_Y, BOX_W, BOX_H)
    end
    return
  end
  if view == 'main' then
    -- (no words here: a ! on what needs you, the rest is in the tooltips)
    -- (drawn after all the buttons, so none of them covers a !)
    for i, v in ipairs({ 'spores', 'frogs', 'fuel' }) do
      if needsYou(obj, v) then badge(mx + 6 + 12, my + ROW_Y[i] - 3) end
    end
    if needsYou(obj, 'mud') then badge(mx + MUD_X + 12, my + MUD_Y - 3) end
  elseif view == 'spores' then
    -- yellow frame: where X / shift click puts the next pile
    local s = nextEmptyPair(obj)
    if s then frame(math.floor(s.x - tn.internals.view.draw_x), math.floor(s.y - tn.internals.view.draw_y), 20, 20, { 250, 210, 70 }) end
    local picks = pairPicks(obj)
    drawMud(mudStats(picks), mx + BOX_X + 3, my + BOX_Y + 2)
    local oids = mudMushrooms(picks)
    local lines = effectLines(oids)
    local tx, ty = mx + BOX_X + 4, my + BOX_Y + 19
    if #oids == 0 then
      text('No mud yet', tx, ty + 3, GREY)
    elseif #lines == 0 then
      text('Does nothing', tx, ty + 3, GREY)
    else
      local short = false
      for _, ln in ipairs(lines) do if textW(ln.text) > BOX_W - 7 then short = true end end
      for i, ln in ipairs(lines) do tn.draw.text(short and ln.short or ln.text, tx, ty + (i - 1) * 8, ln.color) end
    end
  elseif view == 'fuel' then
    local cs = menu.slots[FUEL[3][1]]
    if cs.props.item == '' then
      tn.draw.alpha(0.5)
      tn.draw.sprite('sp_bucket4_item', 1, math.floor(cs.x - game.g.camera.draw_x) + 2, math.floor(cs.y - game.g.camera.draw_y) + 2)
      tn.draw.alpha(1)
    end
  end
end

-------------------------------------------------------------------------------
-- saving: the game loads a save before mods, so the machine is saved looking
-- like a Multicrate (data.tt_real) and turned back into itself on load. The
-- Multicrate copy holds its items and stored spores, so with the mod off you
-- get a Multicrate with your things in it instead of losing them.
-------------------------------------------------------------------------------

local BASE_SLOTS = 60
local LAYOUT = 2 -- 21 slots (the first version had 15)

local function disguiseSave(obj)
  if obj == nil or obj.tt_disguised or obj.scripts.save == nil then return end
  local orig = obj.scripts.save
  obj.scripts.save = function(o, ...)
    local d = orig(o, ...)
    if type(d) == 'table' then
      d.data = d.data or {}
      d.data.tt_real = o.oid
      d.data.tt_layout = LAYOUT
      d.oid = 'crate3'
      local ok = pcall(function()
        local out = {}
        for s = 1, #(d.slots or {}) do out[s] = d.slots[s] end
        for n = 1, 99 do
          local c = o.props.stock['spore' .. n] or 0
          while c > 0 and #out < BASE_SLOTS do
            local k = math.min(c, maxStack())
            out[#out + 1] = { item = 'spore' .. n, count = k, stats = {} }
            c = c - k
          end
        end
        d.slots = out
      end)
      if not ok then d.slots = d.slots or {} end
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
          o.props.already_wiped = true
          o:destroy()
          local copy = {}
          for k, v in pairs(saved) do copy[k] = v end
          copy.oid = OID
          -- the machine's own slots come first; after them are the stored spores
          local own = saved.data.tt_layout == LAYOUT and NSLOTS or 15
          copy.slots = {}
          for s = 1, math.min(own, #(saved.slots or {})) do copy.slots[s] = saved.slots[s] end
          local inst = game.class[OID]:new(saved.x, saved.y, game.g.dictionary[OID], saved.layer)
          inst:call('load', copy)
          inst:call('fixup')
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

-------------------------------------------------------------------------------
-- the class
-------------------------------------------------------------------------------

game.class[OID] = {
  new = function(self, x, y, def, layer)
    local obj = game.class.mobj:new(x, y, def, layer)
    obj:extend(self)
    obj:define({
      working = false,
      error = tn.class.text:new(),
      error_type = 0,
      error_ui = nil,
      stock = {},
      job = nil,
      filter = {},
      view = 'main',
      paused = false,
      was_open = false,
    })
    obj.skeys = { 'stock', 'job' }
    obj.som_first = {}
    -- a plain green window, without the game's item strip at the bottom
    local plain = plainFrame('sp_menu13')
    if plain and obj.menu.slice then
      obj.menu.sprite_id = plain
      obj.menu:resize(obj.menu.w, obj.menu.h)
    end
    local menu = obj.menu
    menu.label = 'SPORE O MATIC' -- (the title font has no '-')
    -- main
    makeViewButton(obj, ROW_Y[1], 'spores')
    makeViewButton(obj, ROW_Y[2], 'frogs')
    makeViewButton(obj, ROW_Y[3], 'fuel')
    for p = 1, 6 do makePairDisplay(obj, p) end
    for k = 1, 3 do for r = 1, 3 do makeColumn(obj, k, r) end end
    makeCraft(obj)
    tag(menu.slots[SLOT_MUD], 'main')
    tag(menu.slots[SLOT_IN], 'none')
    local function back(to) return function() Som.setView(obj, to) end end
    local function backTip() return { title = 'Back', desc = game.g.gamepad and 'Or press B.' or 'Back to the machine.', key = 'b' } end
    -- spores
    obj.som_pairs = {}
    for p = 1, 6 do
      local s = pairSlot(obj, p)
      tag(s, 'spores')
      wrapPairSlot(obj, s)
      obj.som_pairs[p] = s
    end
    for r = 1, 3 do makeResult(obj, r) end
    makeMudBox(obj)
    makeTextButton(menu, SP_PAIR_X[1], BACK_Y, 'spores', 'tt_som_clear', function()
      for p = 1, 6 do
        local s = pairSlot(obj, p)
        if s.props.item ~= '' then toStock(obj, s.props.item, s.props.count); s:call('clear') end
      end
      refreshStores(obj)
      playSound('click')
    end, function() return { title = 'Clear', desc = 'Put all the pair slots back into storage.' } end)
    makeTextButton(menu, SP_PAIR_X[1] + 34, BACK_Y, 'spores', 'tt_som_back', back('main'), backTip) -- (next to Clear)
    makeLeftWindow(obj)
    -- frogs
    obj.som_first.frogs = menu.slots[FROGS[1][1]]
    for _, f in ipairs(FROGS) do tag(menu.slots[f[1]], 'frogs') end
    makeTextButton(menu, BACK_X, BACK_Y, 'frogs', 'tt_som_back', back('main'), backTip)
    -- fuel
    obj.som_first.fuel = menu.slots[FUEL[1][1]]
    for _, f in ipairs(FUEL) do
      tag(menu.slots[f[1]], 'fuel')
      if f[2] then menu.slots[f[1]].props.required = f[2] end -- (shows it faded when empty)
    end
    makeTextButton(menu, BACK_X, BACK_Y, 'fuel', 'tt_som_back', back('main'), backTip)
    -- crate
    obj.som_crate = {}
    for i = 1, CRATE_COLS * CRATE_ROWS do
      local s = game.class.slot:new(6 + ((i - 1) % CRATE_COLS) * 23, 16 + math.floor((i - 1) / CRATE_COLS) * 23, menu,
        { frame = 25, type = 'input', index = 200 + i, allowed = { 'sporex' } })
      s.som_store = 'crate'
      tag(s, 'crate')
      wrapStoreSlot(obj, s)
      table.insert(obj.som_crate, s)
    end
    obj.som_first.crate = obj.som_crate[1]
    makeTextButton(menu, BACK_X, BACK_Y, 'crate', 'tt_som_back', back('spores'), function()
      return { title = 'Back', desc = 'Back to the spore pairs.', key = 'bc' } end)
    menu.scripts.draw = mdraw
    -- the machine itself: animated while crafting
    obj.scripts.draw = function(o)
      local sx = math.floor(o.x + o.scale_ox - tn.internals.view.draw_x)
      local sy = math.floor(o.y + o.scale_oy - tn.internals.view.draw_y)
      if tn.internals.sprites['sp_tt_som_anim'] then
        local f = 1
        if o.props.job and not o.props.paused then f = 2 + math.floor(love.timer.getTime() * 10) % FRAMES end
        tn.draw.sprite('sp_tt_som_anim', f, sx, sy - TOP)
      else
        o:drawself()
      end
      if o.props.error_type == 1 then tn.draw.sprite('sp_bubble_error', 1, sx + 36, sy - 6) end
    end
    Som.setView(obj, 'main', true)
    disguiseSave(obj)
    return obj
  end,

  -- after loading: make the saved data safe to use, and carry on crafting
  fixup = function(self)
    if type(self.props.stock) ~= 'table' then self.props.stock = {} end
    for k, v in pairs(self.props.stock) do
      if not isSpore(k) or type(v) ~= 'number' or v <= 0 then self.props.stock[k] = nil end
    end
    local job = self.props.job
    if type(job) ~= 'table' or type(job.stage) ~= 'number' or job.stage < 1 or job.stage > 4
    or type(job.rows) ~= 'table' or type(job.mud) ~= 'table' or type(job.t) ~= 'number' or type(job.need) ~= 'number' then
      self.props.job = nil
    else
      self:alarm(100, 0.1)
    end
  end,

  change = function(self, slot)
    if self.props.stock == nil or self.som_filling then return end
    -- the menu was opened or closed: start on the main page
    if self.menu.is_open ~= self.props.was_open then
      self.props.was_open = self.menu.is_open
      if self.props.view ~= 'main' then Som.setView(self, 'main', true) end
      self.som_last = {}
      -- (the game then puts you on the mud output: start on Spores instead)
      if self.menu.is_open then S.open_focus = self end
    end
    if slot and slot.som_store then
      readStore(self, slot.som_store)
      -- a pile dropped on a greyed-out spore: sort the storage again, so that
      -- spore shows again and the pile goes to its own place
      if slot.som_ghost and slot.props.item ~= '' then self.som_refill = true end
      -- a greyed-out spore is in storage again (dropped elsewhere): only show it once
      for _, s in ipairs(storeList(self, slot.som_store)) do
        if s.som_ghost and (self.props.stock[s.som_ghost] or 0) > 0 then self.som_refill = true end
      end
      return
    end
    -- a pair slot changed: show the storage again next step (greyed spores)
    if slot and self.som_leftmenu and self.som_leftmenu.is_open then
      for p = 1, 6 do if pairSlot(self, p) == slot then self.som_refill = true end end
    end
    -- spores shift-clicked into the machine go into storage
    local inn = self.menu.slots[SLOT_IN]
    if isSpore(inn.props.item) and inn.props.count > 0 then
      toStock(self, inn.props.item, inn.props.count)
      inn:call('clear')
      refreshStores(self)
    end
  end,

  -- crafting, every 0.1 s
  alarm100 = function(self)
    local job = self.props.job
    if self.destroyed or not job then return end
    local bad = frogProblem(self)
    if not bad and job.stage == 4 and job.t >= job.need - 0.001 then bad = outputProblem(self) end
    if bad then
      if not self.props.paused or self.props.pause_msg ~= bad then game.ui.setError(self, bad, 1) end
      self.props.paused, self.props.pause_msg = true, bad
    else
      if self.props.paused then game.ui.setError(self) end
      self.props.paused = false
      if game.g.game_state == 'GAME' and not game.g.paused and job.t < job.need then job.t = job.t + 0.1 end
      if job.t >= job.need - 0.001 then
        if job.stage == 4 then
          self.props.job = nil
          self.menu.slots[SLOT_MUD]:call('set', 'magicmud', 0, job.mud)
          playSound('plop')
          return
        end
        job.stage = job.stage + 1
        job.t = 0
        job.need = job.stage == 2 and love.math.random(5, 10) or STAGE_TIME[job.stage]
      end
    end
    self:alarm(100, 0.1)
  end,

  -- hammered: drop the stored spores too
  destroy = function(self)
    if S.picker == self then leavePicker(self) end
    if self.som_leftmenu then
      if self.som_leftmenu.is_open then self.som_leftmenu:close() end
      pcall(function() self.som_leftmenu:destroy() end)
    end
    local p = game.g.player
    if not self.props.already_wiped and game.g.game_state == 'GAME' and p and game.g.highlighted_obj == self then
      local ok, equipped = pcall(function() return p:call('equipped').props.item end)
      if ok and type(equipped) == 'string' and equipped:find('hammer') == 1 then
        for sp, c in pairs(self.props.stock or {}) do
          while c > 0 do
            local k = math.min(c, maxStack())
            local item = game.class.item:new(self.x + 16, self.y + 16, sp, k, {})
            item.in_bounds = true
            item.layer = self.layer
            c = c - k
          end
        end
        self.props.stock = {}
      end
    end
    self.props.job = nil
    if S.view_obj == self then S.view_obj = nil end
    game.class.obj.destroy(self)
  end,
}

-------------------------------------------------------------------------------
-- gamepad: move to the nearest button in that direction, across the machine
-- and the spore window; B on a page goes back
-------------------------------------------------------------------------------

local function ourUI()
  local hl = game.g.highlighted_ui
  local m = hl and hl.getMenu and hl:getMenu()
  if m and m.inst and m.inst.oid == OID and not m.inst.destroyed and m.is_open then return hl, m.inst end
end

local function patchNav()
  if S.nav_patched or game.ui == nil or game.ui.findUI == nil then return end
  local orig = game.ui.findUI
  game.ui.findUI = function(menu, direction, additional)
    local cur, obj = ourUI()
    if not (cur and isActive()) then
      return orig(menu, direction, additional)
    end
    local function centre(u)
      return u.x + u.bbox.l + u.bbox.w / 2, u.y + u.bbox.t + u.bbox.h / 2
    end
    local cx, cy = centre(cur)
    local best, best_score = nil, nil
    local uis = {}
    for _, u in ipairs(obj.menu.ui) do uis[#uis + 1] = u end
    if obj.som_leftmenu and obj.som_leftmenu.is_open then
      for _, u in ipairs(obj.som_leftmenu.ui) do uis[#uis + 1] = u end
    end
    for _, u in ipairs(uis) do
      if u ~= cur and u.visible and u.bbox and u.bbox.w and u.som_view then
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

-- spores shift-clicked into the machine never go straight into a pair slot
local function patchAddSlot()
  if S.addslot_patched or game.ui == nil or game.ui.addSlot == nil then return end
  local orig = game.ui.addSlot
  game.ui.addSlot = function(slot, menu, ...)
    local inst = menu and menu.inst
    if inst and inst.oid == OID and inst.som_pairs and isActive() then
      for _, s in ipairs(inst.som_pairs) do s.props.type = 'output' end
      local r = { pcall(orig, slot, menu, ...) }
      for _, s in ipairs(inst.som_pairs) do s.props.type = 'input' end
      if not r[1] then error(r[2], 0) end
      return unpack(r, 2)
    end
    return orig(slot, menu, ...)
  end
  S.addslot_patched = true
end

local function onGamepad(gtype, button)
  if gtype ~= 'pressed' or button ~= 'b' or not isActive() or game.g.game_state ~= 'GAME' then return end
  local obj = S.view_obj
  if obj == nil or obj.destroyed or not obj.menu.is_open or obj.props.view == 'main' then return end
  local view = obj.props.view
  -- the game closes an open picker on B and goes back to its parent, so
  -- hand it one that does nothing, and do the right thing ourselves
  local target
  if (view == 'spores' or view == 'crate') and handToStock(obj) then
    target = game.g.highlighted_ui -- B with spores in hand: put them back
  else
    local to = view == 'crate' and 'spores' or 'main'
    Som.setView(obj, to)
    target = game.g.highlighted_ui -- (the button you came from: setView put you there)
  end
  game.g.highlighted_menu = { oid = 'picker', som_fake = true, close = function() end,
    props = { parent = target and target:getMenu() or obj.menu, target = target } }
end

-------------------------------------------------------------------------------
-- placement: all 9 tiles under the machine must be fine to build on
-------------------------------------------------------------------------------

local function tileOk(x, y, layer)
  local ground = game.collision.getTile(x, y, -1)
  local raw = ground
  local water_id = game.g.tilesets.water:getval(tn.util.gridpos(x), tn.util.gridpos(y))
  local ice = game.g.tilesets.ice:getval(tn.util.gridpos(x), tn.util.gridpos(y)) > 1
  local floor_id = game.collision.getFloor(x, y)
  if game.collision.getLayer(x, y) ~= layer then return false end
  if ground == 'deep' then return ice end
  if ground == 'ocean' then return false end
  if ground == 'water' and floor_id ~= '' and floor_id ~= nil then ground = 'floor' end
  if ground == 'water' and ice then ground = 'floor' end
  if water_id == 42 or water_id == 43 then ground = 'inside' end
  if raw == 'indoor_water' and ground == 'inside' then ground = 'water' end
  if floor_id == 'floor4' then return false end
  if ground == 'water' and game.g.player.layer == 1 then return false end
  if (ground == 'grass' or ground == 'mud') and game.g.player.layer == 0 then return false end
  return tn.util.hasValue(game.g.dictionary[OID].ground, ground)
end

local function beforeClick(btn)
  if btn ~= 1 or game.g.game_state ~= 'GAME' or S.saved_ground then return end
  local p = game.g.player
  local equipped = p and p:call('equipped')
  if equipped == nil or equipped.props.item ~= OID then return end
  local mx = math.floor(game.g.mouse.x + game.g.camera.draw_x)
  local my = math.floor(game.g.mouse.y + game.g.camera.draw_y)
  local tx, ty = mx - 8, my - 8
  if game.g.input:held('SHIFT') and game.g.gamepad ~= true then
    tx = math.floor((game.g.mouse.x + game.g.camera.draw_x) / 16) * 16
    ty = math.floor((game.g.mouse.y + game.g.camera.draw_y) / 16) * 16
  end
  local layer = game.collision.getLayer(tx, ty)
  for dx = -1, 1 do
    for dy = -1, 1 do
      if not tileOk(tx + dx * 16, ty + dy * 16, layer) then
        S.saved_ground = game.g.dictionary[OID].ground
        game.g.dictionary[OID].ground = { 'nowhere' }
        return
      end
    end
  end
end

local function afterClick()
  if S.saved_ground then
    game.g.dictionary[OID].ground = S.saved_ground
    S.saved_ground = nil
  end
end


local function onMouse(mtype, btn, phase)
  if mtype ~= 'pressed' then return end
  if phase ~= 'before' then afterClick(); return end
  if not isActive() or game.g.game_state ~= 'GAME' then return end
  beforeClick(btn)
end

-- every frame: keep the spore window and the inventory in order
local function onStep()
  if next(PLAIN) then plainFrame('sp_menu13') end -- (awake / dream colours)
  -- the stand-in picker B is given is only for that one press: if the game
  -- didn't use it (e.g. standing on a lilypad) don't leave it highlighted,
  -- or nothing else could be used
  local hm = game.g.highlighted_menu
  if hm and hm.som_fake then
    game.g.highlighted_menu = hm.props.parent
    game.g.highlighted_ui = hm.props.target
  end
  local of = S.open_focus
  if of then
    S.open_focus = nil
    if game.g.gamepad and not of.destroyed and of.menu.is_open and (of.props.view or 'main') == 'main'
      and game.g.highlighted_menu == of.menu then
      focusOn(of.som_first.main)
    end
  end
  local obj = S.picker
  if obj then
    if obj.destroyed or not obj.menu.is_open or obj.props.view ~= 'spores' then
      leavePicker(obj)
    else
      if obj.som_refill then
        obj.som_refill = nil
        Som.fill(obj, 'left')
      end
      hideInventory() -- (if the game opened it again)
      if not game.g.steamdeck then placeLeft(obj) end
    end
  elseif S.hidden then
    restoreInventory(nil)
  end
  local vo = S.view_obj
  if game.g.steamdeck and vo and not vo.destroyed and vo.menu.is_open
    and (vo.props.view == 'spores' or vo.props.view == 'crate') then
    pinMachine(vo)
  end
  -- the game keeps one tooltip per trait, so the max and min Umbrage (or
  -- Saturation) slots would share one: make it look again on a new slot
  local hl = game.g.highlighted_ui
  if hl ~= S.last_hl then
    S.last_hl = hl
    if hl and hl.props and hl.props.type == 'trait' and hl.inst and hl.inst.oid == OID then game.g.tooltip_refresh = true end
  end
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

local function mudcowAdd(reg_id, fn)
  game.g.mudcow = game.g.mudcow or {}
  game.g.mudcow.shops = game.g.mudcow.shops or {}
  if game.g.mudcow.shops[reg_id] == nil then game.g.mudcow.shops[reg_id] = fn end
end

local function patchShop()
  if mudcowOn() then
    mudcowAdd('tintans_spore_o_matic', function(api)
      for _, p in ipairs(PART_INFO) do api.add('ribbert', 'machine', { item = p[1], craft = p[4] }) end
      api.add('ribbert', 'machine', { item = OID, craft = MACHINE_CRAFT })
    end)
    return
  end
  for _, p in ipairs(PART_INFO) do pcall(shopAdd, game.g.npc2, p[1]) end
  pcall(shopAdd, game.g.npc2, OID)
end

-------------------------------------------------------------------------------
-- quick store (Y, the quick store key or the button by the hotbar): also fills
-- the Spore-O-Matic's storage and the Spore, Mud and Mushroom Crates. Shared
-- with the other TinTans mods that have storage: each one adds its machines
-- with qsProvider, and the first mod to see a press sorts the bag for all of
-- them (the newest copy of this code does the sorting).
-- Like the game: only the bag and backpacks (not the hotbar), only within 96
-- of you, and a box that already holds that item gets it first (the nearest
-- one if there are more). If none holds it yet, it goes to the nearest box
-- that takes that kind of item.
-------------------------------------------------------------------------------

local QS = (function()
  local QS_VERSION = 1

  local function qsShared()
    local q = game.tt_qstore
    if q == nil then
      q = { providers = {}, last = -1, version = 0 }
      game.tt_qstore = q
    end
    return q
  end

  local function qsBagSlots()
    local out = {}
    local p = game.g.player
    for s = 1, 30 do
      local ps = p.menu.slots[s]
      if ps then
        if s >= 11 then table.insert(out, ps) end
        if ps.props.item:find('backpack') and ps.props.stats and ps.props.stats.bindex then
          for g = 1, #game.g.gobjects do
            local go = game.g.gobjects[g]
            if go.props and go.props.bindex == ps.props.stats.bindex and go.menu then
              for bs = 1, #go.menu.slots do table.insert(out, go.menu.slots[bs]) end
            end
          end
        end
      end
    end
    return out
  end

  local function qsRun()
    local q = qsShared()
    local now = love.timer.getTime()
    if now - q.last < 0.05 then return end -- (the same press, seen by another mod)
    q.last = now
    local p = game.g.player
    if p == nil or p.menu == nil or p.props.onpad then return end
    local boxes = {}
    for _, prov in pairs(q.providers) do
      if prov.active() then
        for _, o in ipairs(prov.list()) do
          if not o.destroyed then
            local d = tn.util.distance(p.x, p.y, o.x, o.y)
            if d <= 96 then table.insert(boxes, { obj = o, prov = prov, d = d }) end
          end
        end
      end
    end
    if #boxes == 0 then return end
    table.sort(boxes, function(a, b) return a.d < b.d end)
    for _, slot in ipairs(qsBagSlots()) do
      local item, count = slot.props.item, slot.props.count
      local def = item ~= '' and game.g.dictionary[item]
      if item ~= '' and (count > 0 or (def and def.singular)) then -- (one mud shows as 0)
        local to
        for _, b in ipairs(boxes) do
          if b.prov.takes(b.obj, item) and b.prov.holds(b.obj, item) then to = b break end
        end
        if to == nil then
          for _, b in ipairs(boxes) do
            if b.prov.takes(b.obj, item) then to = b break end
          end
        end
        if to then
          local stats = tn.util.copy(slot.props.stats or {})
          to.prov.store(to.obj, item, count, stats)
          slot:call('clear')
          -- the game's little "flies into the box" item
          local faker = game.class.item:new(p.x, p.y, item, 1, stats)
          faker.in_bounds = true
          faker.props.faker = true
          faker.props.target = to.obj
          faker.props.pickup = true
        end
      end
    end
    for _, b in ipairs(boxes) do
      if b.prov.after then pcall(b.prov.after, b.obj) end
    end
  end

  local function qsProvider(name, prov)
    local q = qsShared()
    q.providers[name] = prov
    if q.version < QS_VERSION then
      q.version = QS_VERSION
      q.run = qsRun
    end
  end

  local function qsGo()
    local q = game.tt_qstore
    if q and q.run then
      local ok, err = pcall(q.run)
      if not ok then print('[quick store] ' .. tostring(err)) end
    end
  end

  -- the three ways the game quick stores (run before the game's own, so a
  -- Multicrate holding the same thing doesn't get it first)
  local function qsGamepad(gtype, button)
    if gtype == 'pressed' and button == 'y' and game.g.game_state == 'GAME'
      and game.g.highlighted_menu == nil and game.g.player and not game.g.player.props.onpad then
      qsGo()
    end
  end

  local function qsKey()
    if game.g.game_state == 'GAME' and game.g.highlighted_menu == nil and game.g.highlighted_ui == nil
      and game.g.input and game.g.input:held('TARGET') then
      qsGo()
    end
  end

  local function qsPatchButton()
    local p = game.g.player
    local b = p and p.menu and p.menu.qstore_button
    if b == nil or b.tt_qs then return end
    local orig = b.scripts.click
    b.scripts.click = function(...)
      qsGo()
      if orig then return orig(...) end
    end
    b.tt_qs = true
  end

  return { provider = qsProvider, gamepad = qsGamepad, key = qsKey, patchButton = qsPatchButton }
end)()

-- the Spore-O-Matic's storage takes every kind of spore
local function addQuickStore()
  QS.provider('spore-o-matic', {
    active = isActive,
    list = function()
      local out = {}
      tn.util.withObjs(function(o) if o.oid == OID and o.props and o.props.stock then table.insert(out, o) end end)
      return out
    end,
    takes = function(o, item) return isSpore(item) end,
    holds = function(o, item) return (o.props.stock[item] or 0) > 0 end,
    store = function(o, item, count) toStock(o, item, count) end,
    after = function(o) refreshStores(o) end,
  })
end

-------------------------------------------------------------------------------

local function report(err) print('[Spore-O-Matic] ' .. tostring(err)) end

return {
  load = function(mod_id)
    S.mod_id = mod_id
    define()
    pcall(addQuickStore)
    local ok, err = pcall(buildSprites)
    if not ok then report(err) end
    pcall(restoreDisguised)
    return true
  end,
  start = function()
    pcall(restoreDisguised)
  end,
  step = function()
    if not tn.internals.sprites['sp_' .. OID] then pcall(buildSprites) end
    afterClick() -- safety: always put the placement rule back
    pcall(QS.patchButton)
    local ok, err = pcall(onStep)
    if not ok then report(err) end
  end,
  gamepad = function(gtype, button)
    local ok, err = pcall(onGamepad, gtype, button)
    if not ok then report(err) end
    if isActive() then QS.gamepad(gtype, button) end
  end,
  key = function()
    if isActive() then pcall(QS.key) end
  end,
  mouse = function(mtype, btn, phase)
    local ok, err = pcall(onMouse, mtype, btn, phase)
    if not ok then report(err) end
  end,
  tock = function()
    patchShop()
    pcall(patchNav)
    pcall(patchAddSlot)
  end,
}
