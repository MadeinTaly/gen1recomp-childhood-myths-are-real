-- Childhood Mythos Are Real: the playground legends of 1998, made true.
--
-- TRUCK   Mew is under the truck by the S.S. Anne, for whoever has STRENGTH.
-- GHOST   Before the Silph Scope, one of the tower ghosts can be caught.
-- GARDEN  A hidden passage behind Bill's house, with rare Pokemon in it.
-- ANNE    The S.S. Anne comes back after the Elite Four.
-- KID     A kid on the dock keeps score of the other four.
--
-- Turning the mod off must never cost the player their save: lib/home.lua
-- covers the one map it invents, and no myth hands out a new species.

return function(mod)
  -- `require` does not see a mod's own files in game. Any failure here has to
  -- raise: a swallowed one would leave the mod enabled and inert.
  local function lib(name)
    local path = "lib/" .. name .. ".lua"
    local source = assert(mod:read(path), path .. " is missing, reinstall the mod")
    return assert(load(source, "@" .. mod.path .. "/" .. path))()
  end

  -- Each switch is read live by its myth. What a myth registers (a map, an
  -- object) is registered at load whatever the switch says.
  mod.options:define({
    { key = "truck",  label = "THE TRUCK",    type = "toggle", default = true },
    { key = "ghost",  label = "TOWER GHOST",  type = "toggle", default = true },
    { key = "garden", label = "BILLS GARDEN", type = "toggle", default = true },
    { key = "anne",   label = "SS ANNE",      type = "toggle", default = true },
    { key = "kid",    label = "THE KID",      type = "toggle", default = true },
    { key = "rumours", label = "RUMOURS",     type = "toggle", default = false },
  })

  local home = lib("home")
  home.install(mod)

  local common = lib("common")(mod)
  local cells = lib("cells")(mod)

  lib("dock")(mod, common, lib("truck")(common), lib("kid")(common))
  lib("ghost")(mod, common)
  lib("garden")(mod, common, cells, home.GARDEN)
  lib("anne")(mod, common)
  lib("rumours")(mod, common)
end
