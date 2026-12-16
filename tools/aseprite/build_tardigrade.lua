-- Assembles assets/aseprite_src/tardigrade.aseprite (32x24 RGBA)
-- from the 9 exported player spritesheets in assets/sprites/player/*.png
-- Palette & timings match docs/ART_BIBLE.md and docs/TARDIGRADE_BIOLOGY_AND_ANIMATION.md

local FRAME_W = 32
local FRAME_H = 24

local ANIM_DEFS = {
  { name = "idle",       frames = 6, duration = 0.20,  dir = AniDir.FORWARD }, -- 5 FPS
  { name = "crawl",      frames = 8, duration = 0.111, dir = AniDir.FORWARD }, -- 9 FPS
  { name = "climb",      frames = 6, duration = 0.143, dir = AniDir.FORWARD }, -- 7 FPS
  { name = "swim",       frames = 6, duration = 0.143, dir = AniDir.FORWARD }, -- 7 FPS
  { name = "pierce",     frames = 5, duration = 0.083, dir = AniDir.FORWARD }, -- 12 FPS
  { name = "curl_in",    frames = 8, duration = 0.188, dir = AniDir.FORWARD }, -- ~5.33 FPS (1.5s)
  { name = "tun_idle",   frames = 4, duration = 0.333, dir = AniDir.FORWARD }, -- 3 FPS
  { name = "uncurl",     frames = 6, duration = 0.167, dir = AniDir.FORWARD }, -- 6 FPS
  { name = "dehydrated", frames = 4, duration = 0.250, dir = AniDir.FORWARD }, -- 4 FPS
}

local script_path = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/")
local root = script_path:match("^(.*)/tools/aseprite/build_tardigrade%.lua$")
if not root then
  root = "c:/Users/m.olubiec/Desktop/formatki/ai/rozporczak"
end

local spr = Sprite(FRAME_W, FRAME_H, ColorMode.RGBA)
local layer = spr.layers[1]
layer.name = "Tardigrade"

local totalFrames = 0
for _, def in ipairs(ANIM_DEFS) do
  totalFrames = totalFrames + def.frames
end

for i = 2, totalFrames do
  spr:newEmptyFrame()
end

local frameIdx = 1
for _, def in ipairs(ANIM_DEFS) do
  local sheetPath = root .. "/assets/sprites/player/" .. def.name .. ".png"
  local sheet = Image{ fromFile = sheetPath }
  local startFrame = frameIdx

  for f = 0, def.frames - 1 do
    local frameImg = Image(FRAME_W, FRAME_H, ColorMode.RGBA)
    frameImg:drawImage(sheet, Point(-f * FRAME_W, 0))
    if frameIdx == 1 and layer:cel(1) then
      layer:cel(1).image = frameImg
    else
      spr:newCel(layer, frameIdx, frameImg)
    end
    spr.frames[frameIdx].duration = def.duration
    frameIdx = frameIdx + 1
  end

  local tag = spr:newTag(startFrame, frameIdx - 1)
  tag.name = def.name
  tag.aniDir = def.dir
end

spr:saveAs(root .. "/assets/aseprite_src/tardigrade.aseprite")
spr:close()
