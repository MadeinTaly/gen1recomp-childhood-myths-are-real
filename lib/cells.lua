-- Where the player can stand on a base-game map. The blocks live in the
-- player's own ROM, so a hand-written cell is a guess until the engine's
-- walkability table confirms it.

return function(mod)
  local cells = {}

  local Map = select(2, pcall(require, "src.world.Map"))
  if type(Map) ~= "table" or type(Map.new) ~= "function" then Map = nil end

  -- map def -> view, or false for one that cannot be built
  local views = setmetatable({}, { __mode = "k" })
  local function viewOf(mapDef)
    if not (Map and type(mapDef) == "table" and mapDef.blocks) then return nil end
    if views[mapDef] == nil then
      local tileset = mapDef.tileset and mod.content.tilesets:get(mapDef.tileset)
      local ok, view = pcall(Map.new, mapDef, tileset)
      views[mapDef] = ok and view or false
    end
    return views[mapDef] or nil
  end

  -- true / false, or nil when this dataset cannot say
  function cells.standable(mapDef, x, y)
    local view = viewOf(mapDef)
    if not view then return nil end
    local ok, walkable = pcall(function()
      return view:inBounds(x, y) and view:isWalkableCell(x, y) or false
    end)
    if not ok then return nil end
    return walkable
  end

  -- def.width/height are blocks; a block is two cells on a side
  function cells.bounds(mapDef)
    return (tonumber(mapDef.width) or 0) * 2, (tonumber(mapDef.height) or 0) * 2
  end

  -- `preferred` itself unless it is known to be solid, then the closest
  -- standable cell `accept` agrees to. Unknown is not "solid".
  function cells.nearestStandable(mapDef, preferred, accept)
    if cells.standable(mapDef, preferred.x, preferred.y) ~= false then
      return preferred
    end
    local w, h = cells.bounds(mapDef)
    local best, bestDistance
    for y = 0, h - 1 do
      for x = 0, w - 1 do
        if cells.standable(mapDef, x, y) and accept(x, y) then
          local distance = math.abs(x - preferred.x) + math.abs(y - preferred.y)
          if not bestDistance or distance < bestDistance then
            best, bestDistance = { x = x, y = y }, distance
          end
        end
      end
    end
    return best or preferred
  end

  return cells
end
