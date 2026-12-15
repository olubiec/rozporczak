-- Generates assets/aseprite_src/microscope_layers.aseprite and exports VFX/parallax PNGs:
--   assets/sprites/vfx/bg_deep_stems.png   (480x270, tileable horizontally)
--   assets/sprites/vfx/bg_mid_leaves.png   (480x270, tileable horizontally)
--   assets/sprites/vfx/fg_ocular_leaves.png (480x270, framing border leaves)
--   assets/sprites/vfx/light_beam.png      (96x256, soft warm sunlight shaft)
--   assets/sprites/vfx/radial_light.png    (128x128, radial PointLight2D texture)
--   assets/sprites/vfx/spore_particle.png  (8x8, glowing soft mote)

local function rgba(r, g, b, a)
  return Color{ r = r, g = g, b = b, a = a or 255 }
end

local function hex(s, a)
  local r = tonumber(s:sub(2, 3), 16)
  local g = tonumber(s:sub(4, 5), 16)
  local b = tonumber(s:sub(6, 7), 16)
  return rgba(r, g, b, a or 255)
end

local function putWrapX(img, x, y, col)
  if y < 0 or y >= img.height then return end
  local wx = x % img.width
  img:drawPixel(wx, y, col)
end

local function putClamp(img, x, y, col)
  if x >= 0 and x < img.width and y >= 0 and y < img.height then
    img:drawPixel(x, y, col)
  end
end

local function drawAngledLeafletWrapX(img, baseX, baseY, dir, len, width, slope, colMain, colEdge)
  for i = 0, len do
    local t = i / len
    local cx = baseX + dir * i
    local cy = baseY + slope * i + math.sin(t * math.pi) * (-2.0)
    -- Tapered profile: wider near middle, pointed tip
    local hw = math.sin(t * math.pi) * (width * 0.5) + 0.6
    for dy = -math.ceil(hw), math.ceil(hw) do
      local py = math.floor(cy + dy + 0.5)
      local c = (math.abs(dy) >= hw - 0.9 or i >= len - 2) and colEdge or colMain
      putWrapX(img, math.floor(cx + 0.5), py, c)
    end
  end
end

local function drawStalkWrapX(img, baseX, width, swayAmp, swayFreq, colMain, colEdge)
  for y = 0, img.height - 1 do
    local cx = baseX + math.sin(y * swayFreq * (2 * math.pi / img.height) * 40) * swayAmp
    local hw = width * 0.5
    for dx = -math.ceil(hw), math.ceil(hw) do
      local x = math.floor(cx + dx + 0.5)
      local c = (math.abs(dx) >= hw - 1.5) and colEdge or colMain
      putWrapX(img, x, y, c)
    end
  end
end

-- Master aseprite file holding the 3 480x270 layers
local master = Sprite(480, 270, ColorMode.RGBA)
local deepLayer = master.layers[1]
deepLayer.name = "bg_deep_stems"

-- 1. bg_deep_stems (480x270)
local deepImg = Image(480, 270, ColorMode.RGBA)
local DEEP_MAIN = hex("#131C17", 0xE6)
local DEEP_EDGE = hex("#1D2B23", 0xE6)
local DEEP_LEAF = hex("#18241D", 0xD8)

local deepStalks = {
  {x = 40,  w = 22, amp = 8,  phase = 0.0, step = 46, len = 28},
  {x = 135, w = 16, amp = 6,  phase = 1.1, step = 52, len = 24},
  {x = 240, w = 26, amp = 10, phase = 2.3, step = 42, len = 30},
  {x = 345, w = 18, amp = 7,  phase = 0.7, step = 49, len = 25},
  {x = 435, w = 20, amp = 9,  phase = 1.9, step = 44, len = 27},
}
for idx, s in ipairs(deepStalks) do
  drawStalkWrapX(deepImg, s.x, s.w, s.amp, 0.025, DEEP_MAIN, DEEP_EDGE)
  local ly = 14 + (idx * 17) % 28
  local n = 0
  while ly < 262 do
    local dir = ((n + idx) % 2 == 0) and 1 or -1
    local sx = s.x + dir * (s.w * 0.35)
    local slope = -0.35 + ((n % 3) * 0.14)
    drawAngledLeafletWrapX(deepImg, sx, ly, dir, s.len, 10, slope, DEEP_LEAF, DEEP_EDGE)
    ly = ly + s.step + ((n * 7) % 13)
    n = n + 1
  end
end
master.cels[1].image = deepImg

local deepExp = Sprite(480, 270, ColorMode.RGBA)
deepExp.cels[1].image = deepImg
deepExp:saveCopyAs("assets/sprites/vfx/bg_deep_stems.png")
deepExp:close()

-- 2. bg_mid_leaves (480x270)
local midLayer = master:newLayer()
midLayer.name = "bg_mid_leaves"
local midCel = master:newCel(midLayer, 1)
local midImg = Image(480, 270, ColorMode.RGBA)
local MID_STEM = hex("#1F3B2C", 0xCC)
local MID_HIGH = hex("#2D523B", 0xCC)
local MID_LEAF = hex("#274734", 0xBA)

local midStalks = {
  {x = 22,  w = 11, amp = 5, step = 34, len = 22},
  {x = 108, w = 13, amp = 6, step = 38, len = 24},
  {x = 198, w = 10, amp = 4, step = 32, len = 20},
  {x = 294, w = 14, amp = 6, step = 40, len = 26},
  {x = 392, w = 12, amp = 5, step = 35, len = 22},
}
for idx, s in ipairs(midStalks) do
  drawStalkWrapX(midImg, s.x, s.w, s.amp, 0.03, MID_STEM, MID_HIGH)
  local ly = 12 + (idx * 13) % 24
  local n = 0
  while ly < 262 do
    local dir = ((n + idx) % 2 == 0) and 1 or -1
    local sx = s.x + dir * (s.w * 0.35)
    local slope = -0.45 + ((n % 3) * 0.16)
    drawAngledLeafletWrapX(midImg, sx, ly, dir, s.len, 8, slope, MID_LEAF, MID_HIGH)
    ly = ly + s.step + ((n * 5) % 11)
    n = n + 1
  end
end
midCel.image = midImg

local midExp = Sprite(480, 270, ColorMode.RGBA)
midExp.cels[1].image = midImg
midExp:saveCopyAs("assets/sprites/vfx/bg_mid_leaves.png")
midExp:close()

-- 3. fg_ocular_leaves (480x270) — soft blurred moss fronds along top & bottom ocular margins only
local fgLayer = master:newLayer()
fgLayer.name = "fg_ocular_leaves"
local fgCel = master:newCel(fgLayer, 1)
local fgImg = Image(480, 270, ColorMode.RGBA)
local FG_DARK = hex("#0F1A14", 0xCC)
local FG_RIM  = hex("#1E3628", 0xB8)

local function fillEllipseClamp(img, cx, cy, rx, ry, col)
  for y = math.floor(cy - ry), math.ceil(cy + ry) do
    for x = math.floor(cx - rx), math.ceil(cx + rx) do
      local dx = (x - cx) / rx
      local dy = (y - cy) / ry
      if (dx * dx + dy * dy) <= 1.0 then
        putWrapX(img, x, y, col)
      end
    end
  end
end

-- Subtle top and bottom blurred moss tips (leaving entire center 22..248 unobstructed)
local fronds = {
  {cx = 55,  cy = 2,   rx = 42, ry = 10},
  {cx = 210, cy = 1,   rx = 36, ry = 8},
  {cx = 395, cy = 2,   rx = 44, ry = 10},
  {cx = 70,  cy = 268, rx = 46, ry = 12},
  {cx = 240, cy = 269, rx = 38, ry = 9},
  {cx = 415, cy = 268, rx = 48, ry = 12},
}
for _, f in ipairs(fronds) do
  fillEllipseClamp(fgImg, f.cx, f.cy, f.rx + 2, f.ry + 2, FG_RIM)
  fillEllipseClamp(fgImg, f.cx, f.cy, f.rx, f.ry, FG_DARK)
end
fgCel.image = fgImg

local fgExp = Sprite(480, 270, ColorMode.RGBA)
fgExp.cels[1].image = fgImg
fgExp:saveCopyAs("assets/sprites/vfx/fg_ocular_leaves.png")
fgExp:close()

master:saveAs("assets/aseprite_src/microscope_layers.aseprite")
master:close()

-- 4. light_beam.png (96x256)
local beamSpr = Sprite(96, 256, ColorMode.RGBA)
local beamImg = Image(96, 256, ColorMode.RGBA)
for y = 0, 255 do
  local vFade = (1.0 - (y / 255.0)) ^ 1.3
  local center = 30.0 + (y / 255.0) * 34.0
  local halfW = 18.0 + (y / 255.0) * 22.0
  for x = 0, 95 do
    local dist = math.abs(x - center) / halfW
    if dist < 1.0 then
      local hFade = math.cos(dist * math.pi * 0.5)
      local alpha = math.floor(vFade * hFade * hFade * 145)
      if alpha > 0 then
        beamImg:drawPixel(x, y, rgba(0xF7, 0xF1, 0xB2, alpha))
      end
    end
  end
end
beamSpr.cels[1].image = beamImg
beamSpr:saveCopyAs("assets/sprites/vfx/light_beam.png")
beamSpr:close()

-- 5. radial_light.png (128x128)
local radSpr = Sprite(128, 128, ColorMode.RGBA)
local radImg = Image(128, 128, ColorMode.RGBA)
for y = 0, 127 do
  for x = 0, 127 do
    local dx = (x - 63.5) / 63.5
    local dy = (y - 63.5) / 63.5
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 1.0 then
      local falloff = (1.0 - d) ^ 1.8
      local a = math.floor(falloff * 255)
      radImg:drawPixel(x, y, rgba(255, 255, 255, a))
    end
  end
end
radSpr.cels[1].image = radImg
radSpr:saveCopyAs("assets/sprites/vfx/radial_light.png")
radSpr:close()

-- 6. spore_particle.png (8x8)
local spSpr = Sprite(8, 8, ColorMode.RGBA)
local spImg = Image(8, 8, ColorMode.RGBA)
for y = 0, 7 do
  for x = 0, 7 do
    local dx = (x - 3.5) / 3.5
    local dy = (y - 3.5) / 3.5
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 1.0 then
      local a = math.floor(((1.0 - d) ^ 1.4) * 230)
      spImg:drawPixel(x, y, rgba(255, 250, 210, a))
    end
  end
end
spSpr.cels[1].image = spImg
spSpr:saveCopyAs("assets/sprites/vfx/spore_particle.png")
spSpr:close()

print("Generated microscope_layers.aseprite and all 6 VFX PNGs")
