-- Vermilion Dock, shared by the truck and the kid: one patch and one map
-- script for both, because `maps:patch` replaces `objects` instead of growing
-- it. The base dock has no objects, which is what makes the patch safe.

local DOCK = "VERMILION_DOCK"

local function object(index, who)
  return { index = index, name = who.name, sprite = who.sprite,
           x = who.x, y = who.y, movement = "STAY", range = "NONE" }
end

return function(mod, common, truck, kid)
  mod.content.sprites:register(truck.sprite, {
    id = truck.sprite,
    image = "mods/childhood_myths_are_real/assets/truck.png",
    frames = 1,
    walker = false,
  })

  -- The engine talks to an object on the faced cell before it ever reaches
  -- onInteract, and these two carry no TEXT_* id for it to look up. So they
  -- answer here and `next` is not called; everyone else's object falls through.
  mod.hooks:wrap("world.talk", function(next, ow, target)
    local name = type(target) == "table" and target.name or nil
    local game = mod.game
    if game then
      -- switched off they stay silent: `next` would look up a missing text
      if name == kid.name then kid.talk(game, ow) return end
      if name == truck.name then truck.talk(game, ow) return end
    end
    return next(ow, target)
  end)

  if not common.have("maps", DOCK) then return end
  common.live.truck, common.live.kid = true, kid.available

  local objects = { object(1, truck) }
  if kid.available then objects[2] = object(2, kid) end
  mod.content.maps:patch(DOCK, { objects = objects })

  -- for a boot where onInteract is reached first or these are not objects
  mod.content.map_scripts:register(DOCK, {
    onInteract = function(game, ow, fx, fy)
      if kid.available and fx == kid.x and fy == kid.y then return kid.talk(game, ow) end
      if fx == truck.x and fy == truck.y then return truck.talk(game, ow) end
      return false
    end,
  })
end
