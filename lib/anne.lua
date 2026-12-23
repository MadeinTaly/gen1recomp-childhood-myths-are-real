-- The S.S. Anne comes back after the Elite Four. Stepping off her makes her
-- sail again and closes the dock, so she keeps coming back while the truck or
-- the kid still has something to give there.

local Flags = require("src.script.Flags")

local CITY = "VERMILION_CITY"

return function(mod, common)
  if not common.have("maps", CITY) then return end
  common.live.anne = true

  mod.content.map_scripts:register(CITY, {
    onEnter = function(game, _, fromMap)
      if not common.on("anne") then return end
      if common.found("anne") then
        if common.found("truck") and common.found("kid") then return end
        -- not in the same breath as the departure
        if fromMap == "VERMILION_DOCK" then return end
      end
      if not Flags.get(game.save, "EVENT_BEAT_CHAMPION_RIVAL") then return end
      if not Flags.get(game.save, "EVENT_SS_ANNE_LEFT") then return end

      common.remember("anne")
      -- the dock and the ship's maps all key off this one flag
      Flags.clear(game.save, "EVENT_SS_ANNE_LEFT")
      common.say(game, "A ship's horn!\fThe S.S. ANNE has\ncome back into\vport.")
    end,
  })
end
