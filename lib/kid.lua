-- The kid who keeps score of the other four, and has one rumour of his own
-- once they have all come true.

-- Base-game overworld sprites, best portrait first; a dataset that carries
-- none of them gets no kid.
local SPRITES = {
  "SPRITE_GAMEBOY_KID", "SPRITE_YOUNGSTER", "SPRITE_LITTLE_BOY", "SPRITE_BUG_CATCHER",
}

local REWARD_SPECIES, REWARD_LEVEL = "MEWTWO", 70

-- In the order he reports on them. A claim never names a tile or a map.
local MYTHS = {
  { key = "truck", label = "THE TRUCK",
    claim = "SOMETHING SLEEPS\nUNDER A TRUCK\vBY THE DOCK!" },
  { key = "ghost", label = "TOWER GHOST",
    claim = "ONE OF THE GHOSTS\nIN THE TOWER YOU\vCAN CATCH!" },
  { key = "garden", label = "BILLS GARDEN",
    claim = "THERE'S A SECRET\nGARDEN SOMEWHERE\vWITH RARE ONES!" },
  { key = "anne", label = "SS ANNE",
    claim = "THE SHIP COMES\nBACK SOMEDAY,\vI SWEAR IT!" },
}

return function(common)
  -- two cells past the truck, so (4,1) and (6,1) face one object each
  local kid = { name = "CHILDHOOD_MYTHS_KID", x = 6, y = 0 }

  for _, id in ipairs(SPRITES) do
    if common.have("sprites", id) then kid.sprite = id break end
  end

  -- one who could never pay off is worse than none
  kid.available = kid.sprite ~= nil and common.have("pokemon", REWARD_SPECIES)

  local function missingMyths()
    local missing = {}
    for _, myth in ipairs(MYTHS) do
      if not common.found(myth.key) then missing[#missing + 1] = myth end
    end
    return missing
  end

  function kid.talk(game, ow)
    if not common.on("kid") then return false end

    if common.found("kid") then
      common.say(game, "THANKS AGAIN FOR\nBELIEVING ME.")
      return true
    end

    local missing = missingMyths()

    if #missing == 0 then
      common.remember("kid")
      common.encounter(game, ow, REWARD_SPECIES, REWARD_LEVEL,
        "YOU WERE RIGHT\nABOUT ALL OF IT!\fEVEN THIS ONE\nWAS TRUE ALL\vALONG...")
      return true
    end

    if #missing == #MYTHS then
      local myth = MYTHS[math.random(#MYTHS)]
      common.say(game, "MY COUSIN SWEARS\nHE'S SEEN STUFF.\f" .. myth.claim)
      return true
    end

    local pages = { "SO IT WAS TRUE!\nI KNEW IT!" }
    for _, myth in ipairs(missing) do
      pages[#pages + 1] = "STILL LOOKING\nFOR " .. myth.label .. "?"
    end
    common.say(game, table.concat(pages, "\f"))
    return true
  end

  return kid
end
