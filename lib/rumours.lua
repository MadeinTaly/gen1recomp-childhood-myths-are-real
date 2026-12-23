-- RUMOURS on the START menu, for players who ask for it: one vague line per
-- live myth, and whether it has come true.

local Screens = require("src.ui.Screens")

-- A line fits one row of the text box (18 columns) and never names the place
-- or the condition.
local RUMOURS = {
  { key = "truck",  line = "SOMETHING SLEEPS.." },
  { key = "ghost",  line = "NOT ALL ARE DEAD.." },
  { key = "garden", line = "IT GROWS UNSEEN.." },
  { key = "anne",   line = "SHE SAILS BACK.." },
  { key = "kid",    line = "SOMEONE BELIEVES.." },
}

return function(mod, common)
  local function pages()
    local out = {}
    for _, rumour in ipairs(RUMOURS) do
      if common.live[rumour.key] and common.on(rumour.key) then
        out[#out + 1] = rumour.line .. "\n"
          .. (common.found(rumour.key) and "IT WAS TRUE!" or "SO THEY SAY.")
      end
    end
    return out
  end

  mod.hooks:wrap("ui.start_menu.items", function(next, game, items)
    local out = next(game, items)
    if type(out) ~= "table" or mod.options:get("rumours") ~= true or #pages() == 0 then
      return out
    end
    return mod.ui.insertBefore(out, "SAVE", { label = "RUMOURS", onSelect = function()
      -- the row closed the START menu; like the vanilla ones, come back to it
      common.say(game, table.concat(pages(), "\f"), function()
        Screens.push(game, "StartMenu")
      end)
    end })
  end)
end
