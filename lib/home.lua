-- The save-safety guarantee. A save stores its map by id and an engine without
-- the mod refuses to boot on an unknown one, so a save taken inside a map this
-- mod invents is written as Red's bedroom instead.

local GARDEN = "CHILDHOOD_MYTHS_BILLS_GARDEN"

-- Every map the mod invents belongs here, even in a session that did not
-- register it: the save may come from a session that did.
local OUR_MAPS = { [GARDEN] = true }

-- The bed is the solid pair of blocks in the corner; (0,2) is the floor just
-- below it.
local HOME = { map = "REDS_HOUSE_2F", x = 0, y = 2, facing = "down" }

-- Where Red's front door, a LAST_MAP warp, has to lead; the same cell the
-- engine uses for a fresh save.
local TOWN = { id = "PALLET_TOWN", x = 5, y = 6 }

local function rehome(save)
  local p = save and save.player
  if not (p and OUR_MAPS[p.map]) then return false end
  p.map, p.x, p.y, p.facing = HOME.map, HOME.x, HOME.y, HOME.facing
  p.surfing = false
  save.lastOutdoor = { id = TOWN.id, x = TOWN.x, y = TOWN.y }
  return true
end

local function install(mod)
  mod.exports.rehome = rehome
  mod.exports.maps = OUR_MAPS
  mod.exports.home = HOME

  -- fires after the world is captured into the save, before it reaches disk
  mod.events:on("save.writing", function(payload)
    rehome(payload and payload.save)
  end)
end

return { GARDEN = GARDEN, install = install }
