-- The S.S. Anne comes back, once, after the Elite Four.

local Flags = require("src.script.Flags")

local CITY = "VERMILION_CITY"

return function(mod, common)
  if not common.have("maps", CITY) then return end

  mod.content.map_scripts:register(CITY, {
    onEnter = function(game)
      if not common.on("anne") or common.found("anne") then return end
      if not Flags.get(game.save, "EVENT_BEAT_CHAMPION_RIVAL") then return end
      if not Flags.get(game.save, "EVENT_SS_ANNE_LEFT") then return end

      common.remember("anne")
      -- the dock and the ship's maps all key off this one flag
      Flags.clear(game.save, "EVENT_SS_ANNE_LEFT")
      common.say(game, "A ship's horn!\fThe S.S. ANNE has\ncome back into\vport.")
    end,
  })
end
