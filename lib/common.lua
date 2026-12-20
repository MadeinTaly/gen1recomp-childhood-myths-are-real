-- What every myth needs: its switch, its memory, and a way to speak.

local TextBox = require("src.render.TextBox")
local BattleState = require("src.battle.BattleState")

return function(mod)
  local common = {}

  function common.on(key)
    local ok, value = pcall(function() return mod.options:get(key) end)
    if not ok or value == nil then return true end
    return value and true or false
  end

  -- A myth whose map or species the dataset lacks is not registered at all.
  -- mod.content.<name> is a facade with `get` but no `has`; no pcall here, so
  -- a wrong call is loud instead of reading as "no".
  function common.have(registry, id)
    local reg = mod.content[registry]
    return reg ~= nil and reg:get(id) ~= nil
  end

  function common.found(key) return mod.save:get(key) == true end
  function common.remember(key) mod.save:set(key, true) end

  function common.say(game, message)
    game.stack:push(TextBox.new(game, message))
  end

  -- Battle first, text on top: closing the box uncovers the battle.
  -- afterBattle is what blacks the player out on a loss.
  function common.encounter(game, ow, species, level, message)
    local battle = BattleState.newWild(game, species, level)
    if ow and ow.afterBattle then
      battle.onFinish = function(result) ow:afterBattle(result, battle) end
    end
    game.stack:push(battle)
    common.say(game, message)
  end

  return common
end
