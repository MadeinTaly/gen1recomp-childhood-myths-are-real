-- Mew under the truck, for a party that knows STRENGTH.

-- STRENGTH is a party move: Gen 1 data has no HM item ids to look for in the
-- bag. partyKnows also honours the badge gate; the party scan is for a call
-- with no overworld behind it.
local function canUseStrength(game, ow)
  if ow and type(ow.partyKnows) == "function" then
    local ok, mon = pcall(function() return ow:partyKnows("STRENGTH") end)
    if ok then return mon ~= nil end
  end
  for _, mon in ipairs((game.save and game.save.party) or {}) do
    for _, move in ipairs(mon.moves or {}) do
      local id = type(move) == "table" and move.id or move
      if id == "STRENGTH" then return true end
    end
  end
  return false
end

return function(common)
  local truck = {
    name = "CHILDHOOD_MYTHS_TRUCK",
    sprite = "CHILDHOOD_MYTHS_SPRITE_TRUCK",
    -- the walkable strip of the dock is its top two rows, so the player
    -- faces this from (4,1)
    x = 4, y = 0,
  }

  function truck.talk(game, ow)
    if not common.on("truck") then return false end

    if common.found("truck") then
      common.say(game,
        "The TRUCK is where\nyou left it.\fWhatever was under\nit is yours now.")
      return true
    end

    if not canUseStrength(game, ow) then
      common.say(game,
        "A parked TRUCK.\fIt will not budge.\nSomething very\vstrong could\vmove it.")
      return true
    end

    common.remember("truck")
    common.encounter(game, ow, "MEW", 7,
      "You shoved the\nTRUCK aside!\fSomething was\nsleeping under it!")
    return true
  end

  return truck
end
