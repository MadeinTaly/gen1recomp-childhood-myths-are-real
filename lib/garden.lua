-- The garden behind Bill's house: a real map with grass in it, entered from
-- any corner of the house.

local HOUSE = "BILLS_HOUSE"
local STREET = "ROUTE_25"

local WILD = {
  { level = 28, species = "EEVEE" },
  { level = 30, species = "DITTO" },
  { level = 28, species = "EEVEE" },
  { level = 32, species = "CHANSEY" },
  { level = 30, species = "DITTO" },
  { level = 34, species = "PORYGON" },
  { level = 30, species = "LAPRAS" },
  { level = 32, species = "CHANSEY" },
  { level = 34, species = "PORYGON" },
  { level = 36, species = "LAPRAS" },
}

-- OVERWORLD blocks: tall grass, path, and a solid one that reads as fence
local G, P, W = 11, 1, 3
local BLOCKS = {
  W, W, W, W, W, W,
  W, G, G, G, G, W,
  W, G, P, P, G, W,
  W, G, P, P, G, W,
  W, G, G, G, G, W,
  W, W, P, P, W, W,
}

-- used when the dataset cannot say which cells are walkable
local FALLBACK_ENTRY = { x = 0, y = 2 }

local function cellKey(x, y) return x .. "," .. y end

-- The house's door on the street, or nil, which the engine answers with the
-- last heal point.
local function streetDoor(data)
  local street = data.maps[STREET]
  for _, warp in ipairs(street and street.warps or {}) do
    if warp.destMap == HOUSE then return { id = STREET, x = warp.x, y = warp.y } end
  end
  return nil
end

return function(mod, common, cells, GARDEN)
  local slots = {}
  for _, slot in ipairs(WILD) do
    if common.have("pokemon", slot.species) then slots[#slots + 1] = slot end
  end
  if not (common.have("maps", HOUSE) and common.have("tilesets", "OVERWORLD")
          and #slots > 0) then
    return
  end
  common.live.garden = true

  -- A patch replaces `warps`, so the house's own exits are copied from the
  -- record: restating them by hand could seal the player inside.
  local house = mod.content.maps:get(HOUSE)
  local warps, taken = {}, {}
  for _, warp in ipairs(house.warps or {}) do
    warps[#warps + 1] = warp
    taken[cellKey(warp.x, warp.y)] = true
  end
  local firstEntry = #warps + 1

  -- The nearest standable cell to each corner. Never one that already carries
  -- a warp: that would turn the front door into the passage.
  local function free(x, y) return not taken[cellKey(x, y)] end
  local function addEntry(cell)
    taken[cellKey(cell.x, cell.y)] = true
    warps[#warps + 1] = { x = cell.x, y = cell.y, destMap = GARDEN, destWarp = 1 }
  end

  -- A warp on a plain floor tile only fires walking off the map's edge.
  local w, h = cells.bounds(house)
  local function edge(x, y)
    return free(x, y) and (x == 0 or y == 0 or x == w - 1 or y == h - 1)
  end
  local corners = {
    { x = 0, y = 0 }, { x = w - 1, y = 0 },
    { x = 0, y = h - 1 }, { x = w - 1, y = h - 1 },
  }
  for _, corner in ipairs(corners) do
    local cell = cells.nearestStandable(house, corner, edge)
    if free(cell.x, cell.y) and cells.standable(house, cell.x, cell.y) ~= false then
      addEntry(cell)
    end
  end
  if #warps < firstEntry then addEntry(FALLBACK_ENTRY) end

  mod.log:info("garden entrances: %d", #warps - firstEntry + 1)

  mod.content.maps:register(GARDEN, {
    id = GARDEN, label = "BILL'S GARDEN", index = 1001,
    tileset = "OVERWORLD", width = 6, height = 6, borderBlock = W,
    palette = "PALLET",
    blocks = BLOCKS,
    -- cells, not blocks: the path block (2,5) covers x=4..5, y=10..11
    warps = {
      { x = 5, y = 11, destMap = HOUSE, destWarp = firstEntry },
      { x = 6, y = 11, destMap = HOUSE, destWarp = firstEntry },
    },
  })
  mod.content.encounters:register(GARDEN, { grass = { rate = 25, slots = slots } })
  mod.content.maps:patch(HOUSE, { warps = warps })

  -- Outdoor tilesets only let a warp fire in front of a carpet tile, and the
  -- garden's exit has none: unlisted here, there is no walking out.
  if mod.content.field:get("warpCarpets") then
    mod.content.field:patch("warpCarpets", { edgeMaps = { __append = { GARDEN } } })
  end

  -- The passage is a warp record whatever the switch says, so while it is off
  -- the corner leads back to itself.
  mod.hooks:wrap("warp.destination", function(next, destMap, x, y, ctx)
    if destMap == GARDEN and not common.on("garden") then
      return next(HOUSE, ctx.warp.x, ctx.warp.y, ctx)
    end
    return next(destMap, x, y, ctx)
  end)

  mod.content.map_scripts:register(GARDEN, {
    onEnter = function() common.remember("garden") end,
  })

  -- The garden's tileset makes it the last outdoor map on the way out, and the
  -- house's front door is a LAST_MAP warp: left alone it leads back in here.
  mod.content.map_scripts:register(HOUSE, {
    onEnter = function(game, ow)
      if not (ow.lastOutdoor and ow.lastOutdoor.id == GARDEN) then return end
      ow.lastOutdoor = streetDoor(game.data)
      game.save.lastOutdoor = ow.lastOutdoor
    end,
  })
end
