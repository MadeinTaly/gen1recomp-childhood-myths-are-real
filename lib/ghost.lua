-- The tower ghost that can be caught, only while the player has no Scope.
-- The tower's own unidentifiable battles are left alone.

local FLOOR = "POKEMON_TOWER_6F"
local SPECIES, LEVEL = "GASTLY", 30

-- The whole floor is the trigger: one named cell out of some two hundred is
-- one almost nobody steps on. The count keeps it off the stairs, and unlike a
-- roll it cannot fail to happen.
local WALK_BEFORE = 6

local function hasScope(game)
  local inventory = game.save.inventory
  return (inventory and inventory.SILPH_SCOPE or 0) > 0
end

return function(mod, common)
  if not (common.have("maps", FLOOR) and common.have("pokemon", SPECIES)) then return end

  mod.content.map_scripts:register(FLOOR, {
    onStep = function(game, ow)
      if not common.on("ghost") or common.found("ghost") or hasScope(game) then
        return false
      end

      local walked = (mod.save:get("ghostSteps") or 0) + 1
      mod.save:set("ghostSteps", walked)
      if walked < WALK_BEFORE then return false end

      common.remember("ghost")
      common.encounter(game, ow, SPECIES, LEVEL,
        "The air here is\ncold and still.\fA SHAPE notices\nyou, and waits.")
      return true
    end,
  })
end
