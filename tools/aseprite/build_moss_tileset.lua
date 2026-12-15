-- Generates assets/aseprite_src/moss_tileset.aseprite (128x64 RGBA, 8x4 grid of 16x16 tiles)
-- Exports PNG to assets/sprites/tiles/moss_tileset.png
-- Palette strictly follows docs/ART_BIBLE.md (Amber & Moss Microscope)

local spr = Sprite(128, 64, ColorMode.RGBA)
local cel = spr.cels[1]
local img = Image(128, 64, ColorMode.RGBA)

local function rgba(r, g, b, a)
  return Color{ r = r, g = g, b = b, a = a or 255 }
end

local function hex(s, a)
  local r = tonumber(s:sub(2, 3), 16)
  local g = tonumber(s:sub(4, 5), 16)
  local b = tonumber(s:sub(6, 7), 16)
  return rgba(r, g, b, a or 255)
end

local C = {
  CLEAR       = rgba(0, 0, 0, 0),
  -- Deep Peat (Row 0)
  PEAT_DARK   = hex("#121714"),
  PEAT_MID    = hex("#1E2922"),
  PEAT_LIGHT  = hex("#303D31"),
  PEAT_VEIN   = hex("#455443"),
  PEAT_BG     = hex("#0D120F"),
  MYCELIUM    = hex("#849B7A"),
  -- Dense Moss Thicket (Row 1)
  MOSS_DARK   = hex("#1F3B2C"),
  MOSS_MID    = hex("#356343"),
  MOSS_LIGHT  = hex("#5B9455"),
  MOSS_CELL   = hex("#6FA862"),
  BURROW_BG   = hex("#16281F"),
  BURROW_WALL = hex("#233D2E"),
  -- Sunlit Canopy (Row 2)
  CANOPY_DARK = hex("#4E7D3E"),
  CANOPY_MID  = hex("#7FB858"),
  CANOPY_HI   = hex("#B9D96C"),
  CANOPY_GOLD = hex("#F7F1B2"),
  -- Props & Details (Row 3)
  STEM_OUT    = hex("#183024"),
  STEM_BODY   = hex("#356343"),
  STEM_RIB    = hex("#5B9455"),
  STEM_HI     = hex("#89BD66"),
  POLLEN_GOLD = hex("#FFE76B"),
  POLLEN_HI   = hex("#FFF6B3"),
  POLLEN_SH   = hex("#D99B26"),
  ALGAE_GLOW  = hex("#7CC458"),
  ALGAE_HI    = hex("#BDF084"),
  DEW_MAIN    = hex("#5AB6C2", 0xD8),
  DEW_HI      = hex("#C7F2F5", 0xEE),
}

local function tileOrigin(col, row)
  return col * 16, row * 16
end

local function put(tx, ty, x, y, col)
  if x >= 0 and x < 16 and y >= 0 and y < 16 then
    img:drawPixel(tx + x, ty + y, col)
  end
end

local function hash2(x, y, seed)
  local n = (x * 374761393 + y * 668265263 + seed * 1442695041) % 2147483647
  n = ((n * 1103515245) + 12345) % 2147483647
  return n % 100
end

local function fillTile(col, row, baseCol, texCol1, texCol2, seed)
  local tx, ty = tileOrigin(col, row)
  for y = 0, 15 do
    for x = 0, 15 do
      local h = hash2(x + col * 17, y + row * 31, seed)
      local c = baseCol
      if h < 18 and texCol1 then
        c = texCol1
      elseif h >= 82 and texCol2 then
        c = texCol2
      end
      put(tx, ty, x, y, c)
    end
  end
end

local function drawCellularTexture(col, row, darkCol, midCol, lightCol, seed)
  local tx, ty = tileOrigin(col, row)
  for y = 0, 15 do
    for x = 0, 15 do
      local cell = ((x % 4 == 0 or y % 4 == 0) and (x + y) % 2 == 0)
      local h = hash2(x, y, seed + col * 7 + row * 13)
      local c = midCol
      if cell and h < 65 then
        c = darkCol
      elseif h > 78 then
        c = lightCol
      elseif h < 15 then
        c = darkCol
      end
      put(tx, ty, x, y, c)
    end
  end
end

-- =========================================================
-- ROW 0: Deep Peat / Subsoil (#121714, #1E2922, #303D31)
-- =========================================================
-- (0,0) peat top
fillTile(0, 0, C.PEAT_MID, C.PEAT_DARK, C.PEAT_LIGHT, 10)
do
  local tx, ty = tileOrigin(0, 0)
  for x = 0, 15 do
    local bump = ((x * 3 + 1) % 5 == 0) and 1 or 0
    put(tx, ty, x, 0, C.CLEAR)
    if bump == 0 then
      put(tx, ty, x, 0, C.PEAT_LIGHT)
    end
    put(tx, ty, x, 1, C.PEAT_VEIN)
    put(tx, ty, x, 2, C.PEAT_LIGHT)
    if x % 4 == 2 then put(tx, ty, x, 3, C.PEAT_DARK) end
  end
end

-- (1,0) peat fill
fillTile(1, 0, C.PEAT_MID, C.PEAT_DARK, C.PEAT_LIGHT, 21)
do
  local tx, ty = tileOrigin(1, 0)
  for i = 0, 4 do
    put(tx, ty, (i * 3 + 2) % 15, (i * 4 + 3) % 15, C.PEAT_VEIN)
    put(tx, ty, (i * 3 + 3) % 15, (i * 4 + 3) % 15, C.PEAT_DARK)
  end
end

-- (2,0) peat left wall
fillTile(2, 0, C.PEAT_MID, C.PEAT_DARK, C.PEAT_LIGHT, 32)
do
  local tx, ty = tileOrigin(2, 0)
  for y = 0, 15 do
    if (y % 5) == 0 then
      put(tx, ty, 0, y, C.CLEAR)
      put(tx, ty, 1, y, C.PEAT_LIGHT)
    else
      put(tx, ty, 0, y, C.PEAT_LIGHT)
      put(tx, ty, 1, y, C.PEAT_VEIN)
    end
    put(tx, ty, 2, y, C.PEAT_DARK)
  end
end

-- (3,0) peat right wall
fillTile(3, 0, C.PEAT_MID, C.PEAT_DARK, C.PEAT_LIGHT, 43)
do
  local tx, ty = tileOrigin(3, 0)
  for y = 0, 15 do
    if (y % 5) == 2 then
      put(tx, ty, 15, y, C.CLEAR)
      put(tx, ty, 14, y, C.PEAT_LIGHT)
    else
      put(tx, ty, 15, y, C.PEAT_LIGHT)
      put(tx, ty, 14, y, C.PEAT_VEIN)
    end
    put(tx, ty, 13, y, C.PEAT_DARK)
  end
end

-- (4,0) peat underside
fillTile(4, 0, C.PEAT_MID, C.PEAT_DARK, C.PEAT_LIGHT, 54)
do
  local tx, ty = tileOrigin(4, 0)
  for x = 0, 15 do
    put(tx, ty, x, 14, C.PEAT_DARK)
    if x % 3 == 0 then
      put(tx, ty, x, 15, C.PEAT_DARK)
    else
      put(tx, ty, x, 15, C.CLEAR)
    end
  end
end

-- (5,0) peat with pale rootlets/mycelium
fillTile(5, 0, C.PEAT_MID, C.PEAT_DARK, C.PEAT_LIGHT, 65)
do
  local tx, ty = tileOrigin(5, 0)
  local pts = {{2,2},{3,3},{4,4},{5,4},{6,5},{7,6},{8,7},{9,8},{10,10},{11,11},{6,9},{5,10},{4,12},{11,4},{12,3}}
  for _, p in ipairs(pts) do
    put(tx, ty, p[1], p[2], C.MYCELIUM)
  end
end

-- (6,0) peat mossy-top transition
fillTile(6, 0, C.PEAT_MID, C.PEAT_DARK, C.PEAT_LIGHT, 76)
do
  local tx, ty = tileOrigin(6, 0)
  for x = 0, 15 do
    put(tx, ty, x, 0, C.MOSS_LIGHT)
    put(tx, ty, x, 1, C.MOSS_MID)
    put(tx, ty, x, 2, (x % 2 == 0) and C.MOSS_DARK or C.MOSS_MID)
    if x % 3 == 1 then put(tx, ty, x, 3, C.MOSS_DARK) end
  end
end

-- (7,0) dark peat background wall (non-solid)
fillTile(7, 0, C.PEAT_BG, C.PEAT_DARK, C.PEAT_MID, 87)
do
  local tx, ty = tileOrigin(7, 0)
  for y = 2, 14, 4 do
    put(tx, ty, (y + 3) % 14, y, C.PEAT_DARK)
    put(tx, ty, (y + 4) % 14, y + 1, C.PEAT_DARK)
  end
end

-- =========================================================
-- ROW 1: Dense Moss Thicket (#1F3B2C, #356343, #5B9455)
-- =========================================================
-- (0,1) moss platform top
drawCellularTexture(0, 1, C.MOSS_DARK, C.MOSS_MID, C.MOSS_LIGHT, 101)
do
  local tx, ty = tileOrigin(0, 1)
  for x = 0, 15 do
    if x % 4 == 1 then
      put(tx, ty, x, 0, C.MOSS_CELL)
      put(tx, ty, x, 1, C.MOSS_LIGHT)
    else
      put(tx, ty, x, 0, C.MOSS_LIGHT)
      put(tx, ty, x, 1, C.MOSS_CELL)
    end
    put(tx, ty, x, 2, C.MOSS_MID)
  end
end

-- (1,1) cellular moss fill
drawCellularTexture(1, 1, C.MOSS_DARK, C.MOSS_MID, C.MOSS_LIGHT, 112)

-- (2,1) moss left edge
drawCellularTexture(2, 1, C.MOSS_DARK, C.MOSS_MID, C.MOSS_LIGHT, 123)
do
  local tx, ty = tileOrigin(2, 1)
  for y = 0, 15 do
    if y % 4 == 0 then
      put(tx, ty, 0, y, C.CLEAR)
      put(tx, ty, 1, y, C.MOSS_LIGHT)
    else
      put(tx, ty, 0, y, C.MOSS_LIGHT)
      put(tx, ty, 1, y, C.MOSS_CELL)
    end
  end
end

-- (3,1) moss right edge
drawCellularTexture(3, 1, C.MOSS_DARK, C.MOSS_MID, C.MOSS_LIGHT, 134)
do
  local tx, ty = tileOrigin(3, 1)
  for y = 0, 15 do
    if y % 4 == 2 then
      put(tx, ty, 15, y, C.CLEAR)
      put(tx, ty, 14, y, C.MOSS_LIGHT)
    else
      put(tx, ty, 15, y, C.MOSS_LIGHT)
      put(tx, ty, 14, y, C.MOSS_CELL)
    end
  end
end

-- (4,1) moss underside with hanging leaflets
drawCellularTexture(4, 1, C.MOSS_DARK, C.MOSS_MID, C.MOSS_LIGHT, 145)
do
  local tx, ty = tileOrigin(4, 1)
  for x = 0, 15 do
    put(tx, ty, x, 13, C.MOSS_DARK)
    if x % 4 == 1 or x % 4 == 2 then
      put(tx, ty, x, 14, C.MOSS_DARK)
      if x % 4 == 1 then put(tx, ty, x, 15, C.MOSS_MID) else put(tx, ty, x, 15, C.CLEAR) end
    else
      put(tx, ty, x, 14, C.CLEAR)
      put(tx, ty, x, 15, C.CLEAR)
    end
  end
end

-- (5,1) cozy burrow interior backdrop (non-solid)
fillTile(5, 1, C.BURROW_BG, C.PEAT_DARK, C.BURROW_WALL, 156)
do
  local tx, ty = tileOrigin(5, 1)
  for y = 1, 14, 5 do
    for x = 1, 14, 5 do
      put(tx, ty, x, y, C.BURROW_WALL)
      put(tx, ty, x + 1, y, C.BURROW_WALL)
    end
  end
end

-- (6,1) left platform end-cap
drawCellularTexture(6, 1, C.MOSS_DARK, C.MOSS_MID, C.MOSS_LIGHT, 167)
do
  local tx, ty = tileOrigin(6, 1)
  for y = 0, 15 do
    if y < 2 or y > 13 then
      put(tx, ty, 0, y, C.CLEAR)
      put(tx, ty, 1, y, C.CLEAR)
    else
      put(tx, ty, 0, y, C.MOSS_LIGHT)
    end
  end
  for x = 2, 15 do put(tx, ty, x, 0, C.MOSS_CELL) end
end

-- (7,1) right platform end-cap
drawCellularTexture(7, 1, C.MOSS_DARK, C.MOSS_MID, C.MOSS_LIGHT, 178)
do
  local tx, ty = tileOrigin(7, 1)
  for y = 0, 15 do
    if y < 2 or y > 13 then
      put(tx, ty, 15, y, C.CLEAR)
      put(tx, ty, 14, y, C.CLEAR)
    else
      put(tx, ty, 15, y, C.MOSS_LIGHT)
    end
  end
  for x = 0, 13 do put(tx, ty, x, 0, C.MOSS_CELL) end
end

-- =========================================================
-- ROW 2: Sunlit Canopy (#7FB858, #B9D96C, #F7F1B2)
-- =========================================================
-- (0,2) sunlit canopy top
drawCellularTexture(0, 2, C.CANOPY_DARK, C.CANOPY_MID, C.CANOPY_HI, 201)
do
  local tx, ty = tileOrigin(0, 2)
  for x = 0, 15 do
    put(tx, ty, x, 0, (x % 3 == 0) and C.CANOPY_GOLD or C.CANOPY_HI)
    put(tx, ty, x, 1, C.CANOPY_HI)
    put(tx, ty, x, 2, C.CANOPY_MID)
  end
end

-- (1,2) sunlit moss fill
drawCellularTexture(1, 2, C.CANOPY_DARK, C.CANOPY_MID, C.CANOPY_HI, 212)

-- (2,2) sunlit left edge
drawCellularTexture(2, 2, C.CANOPY_DARK, C.CANOPY_MID, C.CANOPY_HI, 223)
do
  local tx, ty = tileOrigin(2, 2)
  for y = 0, 15 do
    if y % 3 == 0 then
      put(tx, ty, 0, y, C.CLEAR)
      put(tx, ty, 1, y, C.CANOPY_GOLD)
    else
      put(tx, ty, 0, y, C.CANOPY_HI)
    end
  end
end

-- (3,2) sunlit right edge
drawCellularTexture(3, 2, C.CANOPY_DARK, C.CANOPY_MID, C.CANOPY_HI, 234)
do
  local tx, ty = tileOrigin(3, 2)
  for y = 0, 15 do
    if y % 3 == 1 then
      put(tx, ty, 15, y, C.CLEAR)
      put(tx, ty, 14, y, C.CANOPY_GOLD)
    else
      put(tx, ty, 15, y, C.CANOPY_HI)
    end
  end
end

-- (4,2) sunlit underside
drawCellularTexture(4, 2, C.CANOPY_DARK, C.CANOPY_MID, C.CANOPY_HI, 245)
do
  local tx, ty = tileOrigin(4, 2)
  for x = 0, 15 do
    put(tx, ty, x, 13, C.CANOPY_DARK)
    if x % 3 == 0 then
      put(tx, ty, x, 14, C.CANOPY_DARK)
      put(tx, ty, x, 15, C.CLEAR)
    else
      put(tx, ty, x, 14, C.CLEAR)
      put(tx, ty, x, 15, C.CLEAR)
    end
  end
end

-- (5,2) thin translucent moss leaf bridge
do
  local tx, ty = tileOrigin(5, 2)
  for x = 0, 15 do
    put(tx, ty, x, 0, C.CANOPY_GOLD)
    put(tx, ty, x, 1, C.CANOPY_HI)
    put(tx, ty, x, 2, C.CANOPY_MID)
    put(tx, ty, x, 3, C.CANOPY_MID)
    put(tx, ty, x, 4, C.CANOPY_DARK)
    if x % 4 == 1 then put(tx, ty, x, 5, C.CANOPY_DARK) end
  end
end

-- (6,2) canopy left frond tip
do
  local tx, ty = tileOrigin(6, 2)
  for y = 1, 12 do
    local startX = math.max(1, math.floor((12 - y) * 0.4))
    for x = startX, 15 do
      local c = C.CANOPY_MID
      if y <= 3 then c = C.CANOPY_GOLD
      elseif y <= 6 then c = C.CANOPY_HI
      elseif y >= 10 then c = C.CANOPY_DARK end
      put(tx, ty, x, y, c)
    end
  end
end

-- (7,2) canopy right frond tip
do
  local tx, ty = tileOrigin(7, 2)
  for y = 1, 12 do
    local endX = math.min(14, 15 - math.floor((12 - y) * 0.4))
    for x = 0, endX do
      local c = C.CANOPY_MID
      if y <= 3 then c = C.CANOPY_GOLD
      elseif y <= 6 then c = C.CANOPY_HI
      elseif y >= 10 then c = C.CANOPY_DARK end
      put(tx, ty, x, y, c)
    end
  end
end

-- =========================================================
-- ROW 3: Climbable Stem & Micro Props
-- =========================================================
local function drawStemCore(tx, ty, yStart, yEnd)
  for y = yStart, yEnd do
    put(tx, ty, 4, y, C.STEM_OUT)
    put(tx, ty, 5, y, C.STEM_BODY)
    put(tx, ty, 6, y, C.STEM_BODY)
    put(tx, ty, 7, y, C.STEM_RIB)
    put(tx, ty, 8, y, C.STEM_HI)
    put(tx, ty, 9, y, C.STEM_BODY)
    put(tx, ty, 10, y, C.STEM_BODY)
    put(tx, ty, 11, y, C.STEM_OUT)
    if y % 4 == 0 then
      for x = 5, 10 do
        put(tx, ty, x, y, C.STEM_RIB)
      end
    end
  end
end

-- (0,3) climbable stem top cap
do
  local tx, ty = tileOrigin(0, 3)
  drawStemCore(tx, ty, 4, 15)
  for x = 5, 10 do put(tx, ty, x, 3, C.STEM_HI) end
  for x = 6, 9 do put(tx, ty, x, 2, C.CANOPY_HI) end
  put(tx, ty, 7, 1, C.CANOPY_GOLD)
  put(tx, ty, 8, 1, C.CANOPY_GOLD)
  -- Top leaflets
  put(tx, ty, 3, 5, C.STEM_RIB); put(tx, ty, 2, 4, C.STEM_HI)
  put(tx, ty, 12, 6, C.STEM_RIB); put(tx, ty, 13, 5, C.STEM_HI)
end

-- (1,3) climbable stem middle ribbed segment with side leaflets
do
  local tx, ty = tileOrigin(1, 3)
  drawStemCore(tx, ty, 0, 15)
  -- Left leaflet
  put(tx, ty, 3, 4, C.STEM_RIB); put(tx, ty, 2, 3, C.STEM_HI); put(tx, ty, 1, 3, C.STEM_HI); put(tx, ty, 2, 4, C.STEM_BODY)
  -- Right leaflet
  put(tx, ty, 12, 11, C.STEM_RIB); put(tx, ty, 13, 10, C.STEM_HI); put(tx, ty, 14, 10, C.STEM_HI); put(tx, ty, 13, 11, C.STEM_BODY)
end

-- (2,3) climbable stem bottom root
do
  local tx, ty = tileOrigin(2, 3)
  drawStemCore(tx, ty, 0, 11)
  for y = 12, 15 do
    put(tx, ty, 5 - (y - 12), y, C.STEM_OUT)
    put(tx, ty, 6 - math.floor((y - 12)/2), y, C.PEAT_VEIN)
    put(tx, ty, 10 + (y - 12), y, C.STEM_OUT)
    put(tx, ty, 9 + math.floor((y - 12)/2), y, C.PEAT_VEIN)
  end
  put(tx, ty, 7, 12, C.STEM_BODY); put(tx, ty, 8, 12, C.STEM_BODY)
  put(tx, ty, 7, 13, C.PEAT_LIGHT); put(tx, ty, 8, 13, C.PEAT_LIGHT)
end

-- (3,3) decorative moss tuft
do
  local tx, ty = tileOrigin(3, 3)
  local blades = {{4,15,9},{6,15,7},{8,15,6},{10,15,8},{12,15,10}}
  for _, b in ipairs(blades) do
    for y = b[3], b[2] do
      local c = (y <= b[3] + 1) and C.CANOPY_HI or ((y <= b[3] + 3) and C.STEM_HI or C.MOSS_MID)
      put(tx, ty, b[1], y, c)
    end
  end
end

-- (4,3) golden pollen grain cluster (#FFE76B/#FFD98A)
do
  local tx, ty = tileOrigin(4, 3)
  local grains = {{6, 11, 3}, {10, 12, 2}, {8, 8, 3}}
  for _, g in ipairs(grains) do
    local cx, cy, r = g[1], g[2], g[3]
    for y = cy - r, cy + r do
      for x = cx - r, cx + r do
        local d2 = (x - cx)^2 + (y - cy)^2
        if d2 <= r * r + 1 then
          local c = C.POLLEN_GOLD
          if x < cx and y < cy then c = C.POLLEN_HI
          elseif x > cx and y > cy then c = C.POLLEN_SH end
          put(tx, ty, x, y, c)
        end
      end
    end
  end
end

-- (5,3) deep glowing spore/algae tuft (#7CC458)
do
  local tx, ty = tileOrigin(5, 3)
  local stalks = {{5, 7}, {8, 5}, {11, 8}}
  for _, s in ipairs(stalks) do
    for y = s[2] + 2, 15 do put(tx, ty, s[1], y, C.MOSS_MID) end
    put(tx, ty, s[1], s[2], C.ALGAE_HI)
    put(tx, ty, s[1] - 1, s[2] + 1, C.ALGAE_GLOW)
    put(tx, ty, s[1] + 1, s[2] + 1, C.ALGAE_GLOW)
    put(tx, ty, s[1], s[2] + 1, C.ALGAE_HI)
  end
end

-- (6,3) burrow dew-bud marker
do
  local tx, ty = tileOrigin(6, 3)
  for y = 9, 15 do put(tx, ty, 7, y, C.MOSS_MID); put(tx, ty, 8, y, C.MOSS_LIGHT) end
  for y = 4, 9 do
    for x = 5, 10 do
      if (x - 7.5)^2 + (y - 6.5)^2 <= 7.0 then
        put(tx, ty, x, y, (y < 6 and x < 8) and C.POLLEN_HI or C.CANOPY_GOLD)
      end
    end
  end
end

-- (7,3) dew glint prop
do
  local tx, ty = tileOrigin(7, 3)
  for y = 7, 14 do
    for x = 5, 10 do
      local d2 = (x - 7.5)^2 + (y - 10.5)^2
      if d2 <= 9.0 then
        put(tx, ty, x, y, (x < 7 and y < 10) and C.DEW_HI or C.DEW_MAIN)
      end
    end
  end
end

cel.image = img
spr:saveAs("assets/aseprite_src/moss_tileset.aseprite")
spr:saveCopyAs("assets/sprites/tiles/moss_tileset.png")
print("Saved moss_tileset.aseprite and exported moss_tileset.png (128x64)")
