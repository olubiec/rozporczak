-- Generates assets/aseprite_src/tardigrade.aseprite (32x24 RGBA)
-- Palette matches docs/ART_BIBLE.md (Amber Tardigrade)

local spr = Sprite(32, 24, ColorMode.RGBA)

local function rgba(r, g, b, a)
  return Color{ r = r, g = g, b = b, a = a or 255 }
end

local C = {
  TRANSPARENT = rgba(0, 0, 0, 0),
  OUTLINE     = rgba(0x4A, 0x23, 0x12, 0xFF), -- #4A2312
  DARK_AMBER  = rgba(0xA8, 0x58, 0x20, 0xFF), -- #A85820
  BASE_AMBER  = rgba(0xE8, 0x9A, 0x3C, 0xFF), -- #E89A3C
  HIGHLIGHT   = rgba(0xFF, 0xD9, 0x8A, 0xFF), -- #FFD98A
  GUT_HINT    = rgba(0x7C, 0xC4, 0x58, 0xCC), -- #7CC458 semi-translucent
  TUN_LIGHT   = rgba(0x9E, 0x63, 0x32, 0xFF), -- #9E6332
  TUN_DARK    = rgba(0x6E, 0x3E, 0x1C, 0xFF), -- #6E3E1C
  DRY_PALE    = rgba(0xB8, 0x8C, 0x5E, 0xFF),
  DRY_SHADE   = rgba(0x78, 0x53, 0x34, 0xFF),
  CLAW        = rgba(0xF7, 0xF1, 0xB2, 0xFF),
}

local function put(img, x, y, col)
  if x >= 0 and x < img.width and y >= 0 and y < img.height then
    img:drawPixel(x, y, col)
  end
end

local function fillEllipse(img, cx, cy, rx, ry, col)
  for y = math.floor(cy - ry), math.ceil(cy + ry) do
    for x = math.floor(cx - rx), math.ceil(cx + rx) do
      local dx = (x - cx) / rx
      local dy = (y - cy) / ry
      if (dx * dx + dy * dy) <= 1.0 then
        put(img, x, y, col)
      end
    end
  end
end

local function outlineOpaque(img, outlineCol)
  local copy = Image(img)
  local dirs = {{1,0}, {-1,0}, {0,1}, {0,-1}}
  for y = 0, copy.height - 1 do
    for x = 0, copy.width - 1 do
      local px = copy:getPixel(x, y)
      if app.pixelColor.rgbaA(px) == 0 then
        for _, d in ipairs(dirs) do
          local nx, ny = x + d[1], y + d[2]
          if nx >= 0 and nx < copy.width and ny >= 0 and ny < copy.height then
            local npx = copy:getPixel(nx, ny)
            if app.pixelColor.rgbaA(npx) > 0 then
              put(img, x, y, outlineCol)
              break
            end
          end
        end
      end
    end
  end
end

local function drawTardigradeBody(img, cx, cy, rx, ry, bodyCol, shadeCol, hiCol, gutCol, facingRight)
  local dir = facingRight and 1 or -1
  -- Plump segmented body
  fillEllipse(img, cx, cy, rx, ry, bodyCol)
  -- Head lobe slightly toward facing dir
  fillEllipse(img, cx + dir * (rx - 2), cy + 1, 3.8, ry - 1.5, bodyCol)
  -- Bottom shadow
  for y = math.floor(cy + 1), math.ceil(cy + ry) do
    for x = math.floor(cx - rx), math.ceil(cx + rx + 2) do
      if x >= 0 and x < img.width and y >= 0 and y < img.height then
        if app.pixelColor.rgbaA(img:getPixel(x, y)) > 0 and y >= cy + ry - 2.2 then
          put(img, x, y, shadeCol)
        end
      end
    end
  end
  -- Top honey highlight
  fillEllipse(img, cx - dir * 1, cy - ry + 2.2, rx * 0.58, 1.4, hiCol)
  -- Segment crease ticks on back
  put(img, math.floor(cx - 3), math.floor(cy - ry + 1), shadeCol)
  put(img, math.floor(cx + 1), math.floor(cy - ry + 1), shadeCol)
  put(img, math.floor(cx + 5), math.floor(cy - ry + 1), shadeCol)
  -- Translucent gut hint
  if gutCol then
    fillEllipse(img, cx - dir * 1, cy, rx * 0.36, ry * 0.38, gutCol)
  end
  -- Mouth / snout tube + tiny eyespot
  put(img, math.floor(cx + dir * (rx + 2)), math.floor(cy + 1), shadeCol)
  put(img, math.floor(cx + dir * (rx + 2)), math.floor(cy + 2), hiCol)
end

local function drawLegs(img, cx, baseY, offsets, legCol)
  local legXs = {cx - 7, cx - 3, cx + 1, cx + 6}
  for i, lx in ipairs(legXs) do
    local ox = offsets[i] and offsets[i][1] or 0
    local oy = offsets[i] and offsets[i][2] or 0
    local px = math.floor(lx + ox)
    local py = math.floor(baseY + oy)
    put(img, px, py, legCol)
    put(img, px, py + 1, legCol)
    put(img, px + 1, py + 1, legCol)
    put(img, px, py + 2, C.CLAW)
  end
end

local function addDetailAfterOutline(img, cx, cy, rx, facingRight, eyeOffsetY)
  local dir = facingRight and 1 or -1
  -- Tiny dark eyespot on head
  put(img, math.floor(cx + dir * (rx - 1)), math.floor(cy - 1 + (eyeOffsetY or 0)), C.OUTLINE)
end

local frameRenderers = {}

-- 1-4: idle (4 frames)
for f = 1, 4 do
  local bob = (f == 2 or f == 3) and 1 or 0
  table.insert(frameRenderers, function(img)
    local cx, cy = 15, 13 + bob
    drawLegs(img, cx, cy + 4, {{0,0},{0,0},{0,0},{0,0}}, C.DARK_AMBER)
    drawTardigradeBody(img, cx, cy, 9.5, 5.5 - bob * 0.3, C.BASE_AMBER, C.DARK_AMBER, C.HIGHLIGHT, C.GUT_HINT, true)
    outlineOpaque(img, C.OUTLINE)
    addDetailAfterOutline(img, cx, cy, 9.5, true, 0)
  end)
end

-- 5-10: crawl (6 frames)
local crawlCycles = {
  {{-1,0}, {1,-1}, {-1,0}, {1,-1}},
  {{0,-1}, {1,0}, {0,-1}, {1,0}},
  {{1,-1}, {0,0}, {1,-1}, {0,0}},
  {{1,0}, {-1,-1}, {1,0}, {-1,-1}},
  {{0,0}, {-1,0}, {0,0}, {-1,0}},
  {{-1,-1}, {0,-1}, {-1,-1}, {0,-1}},
}
for f = 1, 6 do
  local stretch = (f % 3 == 2) and 0.6 or 0
  local bob = (f % 2 == 0) and 0 or 1
  local offs = crawlCycles[f]
  table.insert(frameRenderers, function(img)
    local cx, cy = 15, 13 + bob
    drawLegs(img, cx, cy + 4, offs, C.DARK_AMBER)
    drawTardigradeBody(img, cx, cy, 9.5 + stretch, 5.4 - stretch * 0.4, C.BASE_AMBER, C.DARK_AMBER, C.HIGHLIGHT, C.GUT_HINT, true)
    outlineOpaque(img, C.OUTLINE)
    addDetailAfterOutline(img, cx, cy, 9.5 + stretch, true, 0)
  end)
end

-- 11-14: climb (4 frames, vertical posture)
for f = 1, 4 do
  local stepA = (f % 2 == 1) and -1 or 1
  local stepB = -stepA
  local sway = (f == 2) and -1 or ((f == 4) and 1 or 0)
  table.insert(frameRenderers, function(img)
    local cx, cy = 16 + sway, 12
    -- Vertical body
    fillEllipse(img, cx, cy, 5.2, 8.5, C.BASE_AMBER)
    fillEllipse(img, cx, cy - 6, 4.0, 3.2, C.BASE_AMBER)
    fillEllipse(img, cx - 1, cy - 2, 2.2, 4.0, C.HIGHLIGHT)
    fillEllipse(img, cx + 1, cy + 1, 2.0, 3.2, C.GUT_HINT)
    -- 4 pairs of gripping side legs
    local ys = {cy - 4, cy - 1, cy + 3, cy + 6}
    for i, ly in ipairs(ys) do
      local dy = (i % 2 == 1) and stepA or stepB
      put(img, cx - 6, ly + dy, C.DARK_AMBER)
      put(img, cx - 7, ly + dy, C.CLAW)
      put(img, cx + 6, ly - dy, C.DARK_AMBER)
      put(img, cx + 7, ly - dy, C.CLAW)
    end
    outlineOpaque(img, C.OUTLINE)
    put(img, cx - 2, cy - 7, C.OUTLINE)
    put(img, cx + 2, cy - 7, C.OUTLINE)
  end)
end

-- 15-18: swim (4 frames, paddling gently)
for f = 1, 4 do
  local paddle = math.sin((f - 1) * math.pi * 0.5)
  local floatY = (f == 2 or f == 3) and -1 or 0
  table.insert(frameRenderers, function(img)
    local cx, cy = 15, 12 + floatY
    local offs = {
      {math.floor(paddle), math.floor(math.abs(paddle))},
      {math.floor(-paddle), 1},
      {math.floor(paddle), 1},
      {math.floor(-paddle), math.floor(math.abs(paddle))},
    }
    drawLegs(img, cx, cy + 4, offs, C.DARK_AMBER)
    drawTardigradeBody(img, cx, cy, 9.2, 5.6, C.BASE_AMBER, C.DARK_AMBER, C.HIGHLIGHT, C.GUT_HINT, true)
    outlineOpaque(img, C.OUTLINE)
    addDetailAfterOutline(img, cx, cy, 9.2, true, 0)
  end)
end

-- 19-24: curl_in (6 frames, retracting legs and rounding to tun)
for f = 1, 6 do
  local t = (f - 1) / 5.0
  local rx = 9.2 - t * 3.5
  local ry = 5.5 + t * 0.4
  local col = (f >= 5) and C.TUN_LIGHT or C.BASE_AMBER
  local shade = (f >= 5) and C.TUN_DARK or C.DARK_AMBER
  local legDrop = math.max(0, math.floor((1.0 - t) * 3))
  table.insert(frameRenderers, function(img)
    local cx, cy = 16, 14
    if legDrop > 0 then
      local legXs = {cx - 5, cx - 2, cx + 2, cx + 5}
      for _, lx in ipairs(legXs) do
        put(img, lx, cy + 4, shade)
        if legDrop >= 2 then put(img, lx, cy + 5, shade) end
      end
    end
    fillEllipse(img, cx, cy, rx, ry, col)
    fillEllipse(img, cx, cy + 2, rx * 0.85, ry * 0.5, shade)
    fillEllipse(img, cx - 1, cy - ry + 2, rx * 0.5, 1.3, C.HIGHLIGHT)
    outlineOpaque(img, C.OUTLINE)
  end)
end

-- 25-26: tun_idle (2 frames, ~13x13 compact glassy amber barrel)
for f = 1, 2 do
  local glintShift = (f == 2) and 1 or 0
  table.insert(frameRenderers, function(img)
    local cx, cy = 16, 14
    fillEllipse(img, cx, cy, 5.6, 5.4, C.TUN_LIGHT)
    fillEllipse(img, cx, cy + 2, 5.0, 3.0, C.TUN_DARK)
    -- Segment ridges on tun shell
    put(img, cx - 2, cy - 3, C.TUN_DARK)
    put(img, cx,     cy - 4, C.TUN_DARK)
    put(img, cx + 2, cy - 3, C.TUN_DARK)
    -- Glassy trehalose glint
    put(img, cx - 2 + glintShift, cy - 2, C.HIGHLIGHT)
    put(img, cx - 1 + glintShift, cy - 2, C.HIGHLIGHT)
    outlineOpaque(img, C.OUTLINE)
  end)
end

-- 27-29: dehydrated (3 frames, flattened pale tardigrade)
for f = 1, 3 do
  local twitch = (f == 2) and 1 or 0
  table.insert(frameRenderers, function(img)
    local cx, cy = 15, 17
    fillEllipse(img, cx, cy, 10.2, 3.1, C.DRY_PALE)
    fillEllipse(img, cx, cy + 1, 9.6, 1.8, C.DRY_SHADE)
    put(img, cx - 4, cy - 1, C.DRY_SHADE)
    put(img, cx,     cy - 1, C.DRY_SHADE)
    put(img, cx + 4, cy - 1, C.DRY_SHADE)
    -- Limp splayed legs
    put(img, cx - 8, cy + 3, C.DRY_SHADE)
    put(img, cx - 3, cy + 3 + twitch, C.DRY_SHADE)
    put(img, cx + 3, cy + 3, C.DRY_SHADE)
    put(img, cx + 8, cy + 3, C.DRY_SHADE)
    outlineOpaque(img, C.OUTLINE)
  end)
end

-- Build frames in sprite
for i = 2, #frameRenderers do
  spr:newEmptyFrame()
end

local layer = spr.layers[1]
for i, fn in ipairs(frameRenderers) do
  local img = Image(32, 24, ColorMode.RGBA)
  img:clear(C.TRANSPARENT)
  fn(img)
  if i == 1 and layer:cel(1) then
    layer:cel(1).image = img
  else
    spr:newCel(layer, i, img)
  end
  spr.frames[i].duration = 0.14
end

-- Tags (1-based frame indices)
local function addTag(name, fromF, toF)
  local tag = spr:newTag(fromF, toF)
  tag.name = name
  tag.aniDir = AniDir.FORWARD
end

addTag("idle", 1, 4)
addTag("crawl", 5, 10)
addTag("climb", 11, 14)
addTag("swim", 15, 18)
addTag("curl_in", 19, 24)
addTag("tun_idle", 25, 26)
addTag("dehydrated", 27, 29)

local script_path = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/")
local root = script_path:match("^(.*)/tools/aseprite/build_tardigrade%.lua$")
if not root then
  root = "c:/Users/48782/Desktop/projekty ai/rozporczak"
end
spr:saveAs(root .. "/assets/aseprite_src/tardigrade.aseprite")
spr:close()
