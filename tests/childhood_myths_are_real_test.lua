-- Standalone: luajit mods/childhood_myths_are_real/tests/mythos_test.lua
--
-- The thing this file exists for is the transparency guarantee, not the
-- myths. A myth that does not fire is a disappointment; a save that will
-- not load is somebody's playthrough. So the rehome assertions come first
-- and are the ones written most carefully.
package.path = "./?.lua;./?/init.lua;" .. package.path
if not _G.love then _G.love = require("tests.love_stub") end

local T = require("tests.modkit")
local Data = require("src.core.Data")
Data:load()

local Flags = require("src.script.Flags")
local MapScripts = require("src.script.MapScripts")
local MapLoader = require("src.world.MapLoader")
local BattleState = require("src.battle.BattleState")

local ID = "childhood_myths_are_real"
local DIR = os.getenv("CHILDHOOD_MYTHS_DIR") or "mods/childhood_myths_are_real"

-- CI has no ROM: it boots tests/fixture_data, which is three species and
-- two maps and has none of Kanto in it. The myths are all anchored to real
-- Kanto maps, so those assertions are gated on the dataset actually
-- carrying them -- while the transparency guarantee, which is the part
-- that must never break, is checked on BOTH.
local KANTO = Data.maps.BILLS_HOUSE ~= nil
  and Data.maps.VERMILION_DOCK ~= nil
  and Data.maps.POKEMON_TOWER_6F ~= nil
  and Data.maps.REDS_HOUSE_2F ~= nil

-- The kid reuses a base-game sprite rather than shipping his own art, and
-- mirrors main.lua's own candidate list exactly -- if that list changes
-- there, it has to change here too, or this stops testing what ships.
local KID_SPRITE_CANDIDATES = {
  "SPRITE_GAMEBOY_KID", "SPRITE_YOUNGSTER", "SPRITE_LITTLE_BOY", "SPRITE_BUG_CATCHER",
}
local HAVE_KID_SPRITE = false
for _, id in ipairs(KID_SPRITE_CANDIDATES) do
  if Data.sprites[id] then HAVE_KID_SPRITE = true end
end
local HAVE_KID = KANTO and HAVE_KID_SPRITE and Data.pokemon.MEWTWO ~= nil

-- Snapshot what the base game says BEFORE the mod runs. Anything the mod
-- claims to preserve has to be compared against this, not against itself.
local BASE_BILLS_WARPS = {}
if KANTO then
  for i, w in ipairs(Data.maps.BILLS_HOUSE.warps or {}) do
    BASE_BILLS_WARPS[i] = { x = w.x, y = w.y, destMap = w.destMap }
  end
  T.check(#BASE_BILLS_WARPS >= 2, "the base game's BILLS_HOUSE has its exits")
else
  T.check(true, "fixture dataset: no Kanto, so the map myths are skipped")
end

-- Which maps existed BEFORE the mod ran. Anything new afterwards is the
-- mod's, and every one of those has to be covered by rehome. An earlier
-- version of this test guessed by index >= 1000 and caught the fixture's
-- own two maps instead, which is the wrong answer arrived at confidently.
local BASE_MAPS = {}
for id in pairs(Data.maps) do BASE_MAPS[id] = true end

-- Experimental mods are disabled until the player opts in, and a disabled
-- mod loads clean by never running -- so every assertion below would pass
-- vacuously. Fake the opt-in the way the manager would have written it.
local SaveData = require("src.core.SaveData")
local realLoadOptions = SaveData.loadOptions
SaveData.loadOptions = function(fs)
  local opts = realLoadOptions(fs)
  opts.mods = opts.mods or {}
  opts.mods[ID] = true
  return opts
end
local run = T.sdk.loadMod(DIR, { data = Data })
SaveData.loadOptions = realLoadOptions

T.eq(#run.errors, 0, "loads clean (" .. tostring(run.errors[1]) .. ")")
T.check(run.mod ~= nil and run.mod.enabled,
  "the mod is ENABLED -- otherwise every assertion below is vacuous")
T.check(#(run.loader.optionSchemas[ID] or {}) > 0, "and its body actually ran")

do
  local hasKidOption = false
  for _, row in ipairs(run.loader.optionSchemas[ID] or {}) do
    if row.key == "kid" then hasKidOption = true end
  end
  T.check(hasKidOption, "THE KID has its own OPTIONS toggle, default on")
end

local exports = run.loader.exports[ID]
local GARDEN = "CHILDHOOD_MYTHS_BILLS_GARDEN"

-- The kid stands on VERMILION_DOCK, a map the base game already has, not
-- a map this mod invents -- so `rehome` has nothing new to cover for him.
-- This has to hold true unconditionally, ROM or no ROM, or a save
-- standing next to him would be exactly the kind of hole the header's
-- rule exists to close.
do
  local count = 0
  for _ in pairs(exports.maps or {}) do count = count + 1 end
  T.eq(count, 1, "the kid did not grow the mod a map of its own")
end

local store = run.loader.modOptions[ID] or {}
run.loader.modOptions[ID] = store

-- ------- a game to poke

local Pokemon = require("src.pokemon.Pokemon")

-- A real, healthy party member. Without one BattleState.newWild logs
-- "no healthy party" and hands back a battle marked dead -- which still
-- pushes, so a test that only counted pushes would pass while proving
-- nothing about WHICH battle started.
local function onePokemon()
  local mon = Pokemon.new(Data, "PIDGEY", 20)
  mon.hp = mon.maxHp or mon.hp or 20
  return { mon }
end

local pushed
local function fakeGame(opts)
  opts = opts or {}
  pushed = {}
  return {
    data = Data,
    save = {
      player = { map = opts.map or "PALLET_TOWN", x = 1, y = 1, facing = "down" },
      inventory = opts.inventory or {},
      flags = {},
      pokedex = { seen = {}, owned = {} },
      party = onePokemon(),
      modData = {},
    },
    stack = { push = function(_, st) pushed[#pushed + 1] = st end,
              pop = function() end },
  }
end

-- ------- THE GUARANTEE: a save inside a myth is a save that still loads
--
-- MapLoader.build asserts on an unknown map id and nothing up the chain
-- pcalls it, so a save pointing at CHILDHOOD_MYTHS_BILLS_GARDEN with this mod
-- removed does not lose a myth -- it refuses to boot. rehome is the whole
-- defence.

do
  local save = { player = { map = GARDEN, x = 5, y = 5,
                            facing = "up", surfing = true } }
  local moved = exports.rehome(save)
  T.check(moved, "rehome acts on a save taken inside the garden")
  T.check(save.player.map ~= GARDEN, "the save no longer names the mod's map")

  -- and where it lands has to be a real, standable tile in the BASE game
  local home = exports.home
  T.eq(save.player.map, home.map, "it lands in Red's bedroom")
  if KANTO then
    T.check(Data.maps[home.map] ~= nil,
      "which is a map the base game has, with or without this mod")
    local m = MapLoader.load(Data, home.map)
    T.check(m:isWalkableCell(home.x, home.y),
      ("and (%d,%d) is floor, not a wall or the bed itself")
        :format(home.x, home.y))
  end
  T.eq(save.player.x, home.x, "the save carries that x")
  T.eq(save.player.y, home.y, "and that y")
  T.check(save.player.surfing == false, "and is not left surfing indoors")
end

do
  -- Red's front door is a LAST_MAP warp too, so waking up at home has to
  -- bring the town outside it along
  local save = { player = { map = GARDEN, x = 5, y = 5, facing = "up" },
                 lastOutdoor = { id = "ROUTE_25", x = 45, y = 3 } }
  exports.rehome(save)
  T.eq(save.lastOutdoor.id, "PALLET_TOWN", "the door downstairs opens on Pallet Town")

  local elsewhere = { id = "ROUTE_25", x = 45, y = 3 }
  save = { player = { map = "BILLS_HOUSE", x = 2, y = 6 }, lastOutdoor = elsewhere }
  exports.rehome(save)
  T.eq(save.lastOutdoor, elsewhere, "a save on a base map keeps its own")
end

do
  -- it must not touch anybody else's save
  local save = { player = { map = "CERULEAN_CITY", x = 9, y = 9, facing = "left" } }
  local moved = exports.rehome(save)
  T.check(not moved, "rehome leaves a save on a vanilla map alone")
  T.eq(save.player.map, "CERULEAN_CITY", "the map is untouched")
  T.eq(save.player.x, 9, "and so is the position")
end

do
  -- every map the mod invents must be in the list rehome checks, or the
  -- guarantee has a hole in it exactly the shape of the map somebody forgot
  local declared = exports.maps or {}
  local added = {}
  for id in pairs(Data.maps) do
    if not BASE_MAPS[id] then added[#added + 1] = id end
  end
  if KANTO then
    T.check(#added > 0, "the mod registered at least one map of its own")
  end
  for _, id in ipairs(added) do
    T.check(declared[id],
      ("%s is a map this mod invented, and rehome covers it"):format(id))
  end
end

-- ------- the garden

if KANTO then
  T.check(Data.maps[GARDEN] ~= nil, "the garden is registered")
  local ok, err = pcall(MapLoader.load, Data, GARDEN)
  T.check(ok, "and it LOADS (" .. tostring(not ok and err or "") .. ")")

  local m = MapLoader.load(Data, GARDEN)
  local grass, floor = 0, 0
  for y = 0, 11 do
    for x = 0, 11 do
      if m:isGrassCell(x, y) then grass = grass + 1 end
      if m:isWalkableCell(x, y) then floor = floor + 1 end
    end
  end
  T.check(grass > 0, "it has tall grass, so the encounters can happen")
  T.check(floor > grass, "and floor to stand on besides the grass")

  local enc = Data.encounters and Data.encounters[GARDEN]
  T.check(enc and enc.grass and #enc.grass.slots > 0, "the grass has a table")

  -- Every species here has to exist WITHOUT this mod, or a Pokemon caught
  -- in the garden is a corrupt party slot the day the mod is uninstalled.
  local bad = {}
  for _, slot in ipairs(enc.grass.slots) do
    local def = Data.pokemon[slot.species]
    if not def or not def.dex then bad[#bad + 1] = tostring(slot.species) end
  end
  T.eq(#bad, 0, "every species in the garden is a base-game one ("
    .. table.concat(bad, " ") .. ")")

  -- the way in and the way out
  local toGarden
  for _, w in ipairs(Data.maps.BILLS_HOUSE.warps or {}) do
    if w.destMap == GARDEN then toGarden = w end
  end
  T.check(toGarden ~= nil, "Bill's house has a way into the garden")
  local back = false
  for _, w in ipairs(Data.maps[GARDEN].warps or {}) do
    if w.destMap == "BILLS_HOUSE" then back = true end
  end
  T.check(back, "and the garden has a way back out")
end

-- ------- the regression that would seal a player in
--
-- BILLS_HOUSE is patched to add the garden warp, and a record patch
-- REPLACES a field rather than growing it. Restating the original two is
-- easy to get wrong and the damage only shows up for someone who already
-- walked in.

if KANTO then
  local warps = Data.maps.BILLS_HOUSE.warps or {}
  for _, base in ipairs(BASE_BILLS_WARPS) do
    local kept = false
    for _, w in ipairs(warps) do
      if w.x == base.x and w.y == base.y and w.destMap == base.destMap then
        kept = true
      end
    end
    T.check(kept, ("the original exit at %d,%d still leads to %s")
      :format(base.x, base.y, base.destMap))
  end
end

-- ------- the truck

if KANTO then
  T.check(Data.sprites.CHILDHOOD_MYTHS_SPRITE_TRUCK ~= nil, "the truck sprite is registered")
  local truck
  for _, o in ipairs(Data.maps.VERMILION_DOCK.objects or {}) do
    if o.sprite == "CHILDHOOD_MYTHS_SPRITE_TRUCK" then truck = o end
  end
  T.check(truck ~= nil, "and the truck is on the dock")

  local dock = MapScripts.get("VERMILION_DOCK")
  T.check(dock and dock.onInteract, "the dock has an onInteract")

  -- facing anything else does nothing at all
  local g = fakeGame()
  T.check(not dock.onInteract(g, nil, 20, 5), "facing empty pier does nothing")
  T.eq(#pushed, 0, "and pushes nothing")

  -- the legend was specific: you needed STRENGTH
  g = fakeGame()
  T.check(dock.onInteract(g, nil, truck.x, truck.y),
    "facing the truck without STRENGTH is handled")
  T.eq(#pushed, 1, "it says something")
  local wild = 0
  for _, st in ipairs(pushed) do if st and st.isBattle then wild = wild + 1 end end
  T.eq(wild, 0, "but no Mew: the truck does not budge without STRENGTH")

  -- with it
  g = fakeGame({ inventory = { HM_STRENGTH = 1 } })
  T.check(dock.onInteract(g, nil, truck.x, truck.y), "with STRENGTH it fires")
  T.check(#pushed >= 2, "a message and something under it")
  local battle
  for _, st in ipairs(pushed) do if st and st.kind == "wild" then battle = st end end
  T.check(battle ~= nil, "what is under the truck is a WILD BATTLE")
  T.check(battle and not battle.dead,
    "a real one -- not the dead battle newWild hands back with no party")
  T.eq(battle and battle.enemy and battle.enemy.name, "MEW",
    "and it is MEW, which is the entire point of the myth")
  T.check(battle and tostring(battle.introText):find("MEW", 1, true) ~= nil,
    "the player reads \"Wild MEW appeared!\" -- got "
      .. tostring(battle and battle.introText))
  T.check(run.loader.modSave[ID] and run.loader.modSave[ID].truck == true,
    "and the mod remembers, so it cannot be farmed")

  -- second time
  g = fakeGame({ inventory = { HM_STRENGTH = 1 } })
  dock.onInteract(g, nil, truck.x, truck.y)
  local again = 0
  for _, st in ipairs(pushed) do if st and st.isBattle then again = again + 1 end end
  T.eq(again, 0, "the second look finds nothing under it")
end

-- ------- the kid

-- He shares the truck's patch call and the truck's map script, which is
-- exactly the arrangement the header warns about: a second `maps:patch`
-- on this map would have replaced `objects` wholesale and erased the
-- truck. So the first thing worth proving is that both are still here
-- together, before anything about the kid himself.
if HAVE_KID then
  local truck, kid
  for _, o in ipairs(Data.maps.VERMILION_DOCK.objects or {}) do
    if o.sprite == "CHILDHOOD_MYTHS_SPRITE_TRUCK" then truck = o end
    if o.name == "CHILDHOOD_MYTHS_KID" then kid = o end
  end
  T.check(truck ~= nil, "the truck is still on the dock")
  T.check(kid ~= nil, "and so is the kid")
  T.eq(kid and kid.x, 6, "standing two tiles past it")
  T.eq(kid and kid.y, 0, "on the same walkable row")

  local dock = MapScripts.get("VERMILION_DOCK")

  -- THE KID off: facing him does nothing, same as any other switch here
  run.loader.modSave[ID] = {}
  store.kid = false
  local g = fakeGame()
  T.check(not dock.onInteract(g, nil, kid.x, kid.y), "THE KID off: he says nothing")
  T.eq(#pushed, 0, "and pushes nothing")
  store.kid = nil

  -- nothing found yet: he still talks, but names exactly one rumour, and
  -- gives away no coordinate -- the tile he stands on names none of them
  run.loader.modSave[ID] = {}
  g = fakeGame()
  T.check(dock.onInteract(g, nil, kid.x, kid.y), "with nothing found, he talks")
  T.eq(#pushed, 1, "one box")
  T.eq(pushed[1] and #pushed[1].pages, 2, "an intro page and one claim")
  local claimLine = pushed[1] and pushed[1].pages[2] and pushed[1].pages[2][1]
  local claims = {
    "SOMETHING SLEEPS", "ONE OF THE GHOSTS", "THERE'S A SECRET", "THE SHIP COMES",
  }
  local isClaim = false
  for _, line in ipairs(claims) do if claimLine == line then isClaim = true end end
  T.check(isClaim, "and it is one of the four rumours, not a coordinate -- got "
    .. tostring(claimLine))
  T.check(not (run.loader.modSave[ID] and run.loader.modSave[ID].kid),
    "talking about it is not the same as being owed the reward")

  -- some found, some not: he admits the ones you proved, then names every
  -- myth still outstanding, one per page -- deterministic here because
  -- only one is left
  run.loader.modSave[ID] = { truck = true, ghost = true, garden = true }
  g = fakeGame()
  T.check(dock.onInteract(g, nil, kid.x, kid.y), "with three of four found, he talks")
  T.eq(#pushed, 1, "still one box")
  T.eq(pushed[1] and #pushed[1].pages, 2, "the acknowledgement and the one still missing")
  local missingLine = pushed[1] and pushed[1].pages[2] and pushed[1].pages[2][2]
  T.check(missingLine and missingLine:find("SS ANNE", 1, true) ~= nil,
    "and it names the S.S. ANNE by name -- got " .. tostring(missingLine))

  -- all four: the payoff, gated on every one of them and not one fewer
  run.loader.modSave[ID] = { truck = true, ghost = true, garden = true, anne = false }
  g = fakeGame()
  dock.onInteract(g, nil, kid.x, kid.y)
  local earlyBattle
  for _, st in ipairs(pushed) do if st and st.kind == "wild" then earlyBattle = st end end
  T.check(earlyBattle == nil, "three of four proven is not four of four: no reward yet")

  run.loader.modSave[ID] = { truck = true, ghost = true, garden = true, anne = true }
  g = fakeGame()
  T.check(dock.onInteract(g, nil, kid.x, kid.y), "with all four found, he pays off")
  T.check(#pushed >= 2, "a message and something under it, same shape as the other myths")
  local reward
  for _, st in ipairs(pushed) do if st and st.kind == "wild" then reward = st end end
  T.check(reward ~= nil, "the payoff is a WILD BATTLE")
  T.check(reward and not reward.dead, "a real one")
  T.eq(reward and reward.enemy and reward.enemy.name, "MEWTWO",
    "and it is MEWTWO -- the other big schoolyard claim, not a second MEW")
  T.check(run.loader.modSave[ID] and run.loader.modSave[ID].kid == true,
    "and the mod remembers, so this cannot be farmed")

  -- second time: he has nothing left to keep score of
  g = fakeGame()
  dock.onInteract(g, nil, kid.x, kid.y)
  local again = 0
  for _, st in ipairs(pushed) do if st and st.kind == "wild" then again = again + 1 end end
  T.eq(again, 0, "and the second visit hands out nothing more")

  run.loader.modSave[ID] = {}
elseif KANTO then
  T.check(true,
    "this dataset has no known kid sprite id and/or no MEWTWO, so no kid -- "
      .. "the honest outcome, not a validation error")
end

-- ------- the option actually switches a myth off

if KANTO then
  run.loader.modSave[ID] = {}
  store.truck = false
  local dock = MapScripts.get("VERMILION_DOCK")
  local truck
  for _, o in ipairs(Data.maps.VERMILION_DOCK.objects or {}) do
    if o.sprite == "CHILDHOOD_MYTHS_SPRITE_TRUCK" then truck = o end
  end
  local g = fakeGame({ inventory = { HM_STRENGTH = 1 } })
  T.check(not dock.onInteract(g, nil, truck.x, truck.y),
    "THE TRUCK off: the truck is just a truck again")
  T.eq(#pushed, 0, "and nothing happens at all")
  store.truck = nil
end

-- ------- the ghost

if KANTO then
  run.loader.modSave[ID] = {}
  local tower = MapScripts.get("POKEMON_TOWER_6F")
  T.check(tower and tower.onStep, "the tower has an onStep")

  local g = fakeGame()
  T.check(not tower.onStep(g, nil, 9, 9), "an ordinary tile in the tower is quiet")

  -- with the Scope the ghosts are named, and the myth is over
  g = fakeGame({ inventory = { SILPH_SCOPE = 1 } })
  T.check(not tower.onStep(g, nil, 3, 10),
    "with the SILPH SCOPE there is no myth left to have")
  T.eq(#pushed, 0, "so nothing happens")

  -- without it
  g = fakeGame()
  T.check(tower.onStep(g, nil, 3, 10), "without it, the shape turns round")
  T.check(#pushed >= 2, "text, and a battle under it")
  local ghost
  for _, st in ipairs(pushed) do if st and st.kind == "wild" then ghost = st end end
  T.check(ghost and not ghost.dead, "a real wild battle")
  T.check(ghost and ghost.enemy and ghost.enemy.name ~= nil,
    "against something you can throw a ball at")
  local lvl = ghost and ghost.enemy and ghost.enemy.mon and ghost.enemy.mon.level
  T.check((lvl or 0) >= 25,
    "and it is no ordinary tower encounter: level " .. tostring(lvl))

  g = fakeGame()
  T.check(not tower.onStep(g, nil, 3, 10), "and only ever once")
end

-- ------- the S.S. Anne

if KANTO then
  run.loader.modSave[ID] = {}
  local city = MapScripts.get("VERMILION_CITY")
  T.check(city and city.onEnter, "Vermilion has an onEnter")

  -- mid-game: the ship is gone and stays gone
  local g = fakeGame()
  Flags.set(g.save, "EVENT_SS_ANNE_LEFT")
  city.onEnter(g, nil)
  T.check(Flags.get(g.save, "EVENT_SS_ANNE_LEFT"),
    "before the Elite Four the ship is still gone")
  T.eq(#pushed, 0, "and nothing announces itself")

  -- after the champion
  g = fakeGame()
  Flags.set(g.save, "EVENT_SS_ANNE_LEFT")
  Flags.set(g.save, "EVENT_BEAT_CHAMPION_RIVAL")
  city.onEnter(g, nil)
  T.check(not Flags.get(g.save, "EVENT_SS_ANNE_LEFT"),
    "after the champion the S.S. ANNE comes back")
  T.check(#pushed >= 1, "and you hear the horn")

  -- a save that never had the ship leave is untouched
  run.loader.modSave[ID] = {}
  g = fakeGame()
  Flags.set(g.save, "EVENT_BEAT_CHAMPION_RIVAL")
  city.onEnter(g, nil)
  T.eq(#pushed, 0, "a player whose ship never sailed hears nothing")
end

-- ------- the art is ours, and is a legal object sprite

do
  local path = Data.sprites.CHILDHOOD_MYTHS_SPRITE_TRUCK.image
  T.check(type(path) == "string" and path:find("childhood_myths_are_real", 1, true),
    "the truck's art comes from this mod, not from the ROM cache")
  T.check(Data.sprites.CHILDHOOD_MYTHS_SPRITE_TRUCK.source == nil,
    "and carries no ROM source line")
end

-- A dataset of its own. It inherits only methods from the Data singleton: the
-- namespaces an earlier load filled in would collide with a second one.
local function freshData()
  return setmetatable(T.fixtures.fresh(), { __index = function(_, k)
    local v = Data[k]
    if type(v) == "function" then return v end
    return nil
  end })
end

-- ------- the cells are put to the map, not taken on trust
--
-- This is the section the 0.2.0 suite could not have: every assertion above
-- that touches a Kanto map is gated on the dataset carrying one, and CI's
-- fixture does not -- so the myths were never registered there and the
-- suite passed while three of them could not fire on a real cartridge.
-- (Reported: the ghost and the garden "just don't happen".)
--
-- So the dataset is BUILT here, with a tileset that has real collision in
-- it: block 0 is wall, block 1 is floor. That makes it possible to put the
-- authored cell on a wall on purpose -- which is the failure that was
-- shipping -- and assert the myth relocates onto a cell the player can
-- stand on rather than never firing.
do
  local D = freshData()

  local SOLID, FLOOR = 0, 1
  local function tiles(id)
    local b = {}
    for i = 1, 16 do b[i] = id end
    return b
  end
  D.tilesets = D.tilesets or {}
  D.tilesets.OVERWORLD = { id = "OVERWORLD",
    blocks = { tiles(SOLID), tiles(FLOOR) }, walkable = { FLOOR } }

  -- solid: cells to make wall, in CELL coordinates (a block is 2 cells)
  local function map(id, w, h, solid, warps)
    local blocks = {}
    for i = 1, w * h do blocks[i] = 1 end
    for _, c in ipairs(solid or {}) do
      local bx, by = math.floor(c.x * 2 / 4), math.floor((c.y * 2 + 1) / 4)
      blocks[by * w + bx + 1] = 0
    end
    D.maps[id] = { id = id, label = id, index = 900, tileset = "OVERWORLD",
      width = w, height = h, borderBlock = 0, palette = "PALLET",
      blocks = blocks, warps = warps or {}, objects = {} }
  end

  -- the authored cells are walls here, which is the whole point
  map("POKEMON_TOWER_6F", 9, 10, { { x = 3, y = 10 } })
  map("BILLS_HOUSE", 4, 4, { { x = 0, y = 2 }, { x = 0, y = 0 }, { x = 2, y = 0 } }, {
    { x = 4, y = 6, destMap = "ROUTE_25", destWarp = 1 },
    { x = 5, y = 6, destMap = "ROUTE_25", destWarp = 1 },
  })
  map("VERMILION_DOCK", 14, 6)
  map("VERMILION_CITY", 20, 18)
  D.field = D.field or {}
  D.field.warpCarpets = { edgeMaps = { "SS_ANNE_3F" }, function2Maps = {},
    function2Tilesets = { "OVERWORLD" }, ssAnneBow = { map = "SS_ANNE_BOW", tile = 21 },
    tiles = { down = { 18 }, left = { 26 }, right = { 15 }, up = { 92 } } }
  map("REDS_HOUSE_2F", 4, 4)

  local template = select(2, next(D.pokemon))
  for _, id in ipairs({ "GASTLY", "MEW", "MEWTWO", "EEVEE", "DITTO",
                        "CHANSEY", "PORYGON", "LAPRAS" }) do
    if not D.pokemon[id] then
      local copy = {}
      for k, v in pairs(template) do copy[k] = v end
      copy.id, copy.name = id, id
      D.pokemon[id] = copy
    end
  end
  D.sprites = D.sprites or {}
  local anySprite = select(2, next(D.sprites))
  if anySprite and not D.sprites.SPRITE_GAMEBOY_KID then
    local copy = {}
    for k, v in pairs(anySprite) do copy[k] = v end
    copy.id = "SPRITE_GAMEBOY_KID"
    D.sprites.SPRITE_GAMEBOY_KID = copy
  end

  SaveData.loadOptions = function(fs)
    local opts = realLoadOptions(fs)
    opts.mods = opts.mods or {}
    opts.mods[ID] = true
    return opts
  end
  local kanto = T.sdk.loadMod(DIR, { data = D })
  SaveData.loadOptions = realLoadOptions
  T.eq(#kanto.errors, 0,
    "loads clean on a Kanto-shaped dataset (" .. tostring(kanto.errors[1]) .. ")")

  local Map = require("src.world.Map")
  local towerView = Map.new(D.maps.POKEMON_TOWER_6F, D.tilesets.OVERWORLD)
  T.check(not towerView:isWalkableCell(3, 10),
    "the authored tower cell is a wall in this dataset -- the test means "
    .. "something only because it is")

  -- MapScripts composes off the Data SINGLETON, and this load registered
  -- into D -- so the chains have to be the ones under test for the length
  -- of this block, and the singleton's own put back after it.
  -- The base scripts have to be there too: the game attaches them at boot.
  require("data.scripts.init")
  local realChains = Data.map_scripts
  Data.map_scripts = D.map_scripts
  MapScripts.invalidate("POKEMON_TOWER_6F")
  MapScripts.invalidate("VERMILION_DOCK")

  local pushedHere
  local function gameWithScope()
    return {
      data = D,
      save = { player = {}, inventory = { SILPH_SCOPE = 1 }, flags = {},
               pokedex = { seen = {}, owned = {} }, modData = {},
               party = { { species = "GASTLY", level = 20, hp = 30,
                           maxHp = 30, moves = {} } } },
      stack = { push = function() end, pop = function() end },
    }
  end

  local function game(party)
    pushedHere = {}
    return {
      data = D,
      save = { player = {}, inventory = {}, flags = {},
               pokedex = { seen = {}, owned = {} }, modData = {},
               party = party or { { species = "GASTLY", level = 20,
                                    hp = 30, maxHp = 30, moves = {} } } },
      stack = { push = function(_, st) pushedHere[#pushedHere + 1] = st end,
                pop = function() end },
    }
  end

  local tower = MapScripts.get("POKEMON_TOWER_6F")
  T.check(tower and tower.onStep, "the tower still has an onStep")

  -- THE FLOOR is the trigger now, not a cell. 0.2.0 named one cell out of
  -- roughly two hundred and 0.3.0-beta.1 only moved that cell off a wall;
  -- either way a player climbing the tower walks a dozen cells and meets
  -- neither. So: walk about on 6F without the Scope and it happens.
  local steps, firedOn = 0, nil
  for i = 1, 12 do
    if not firedOn and tower.onStep(game(), nil, 5 + (i % 3), 9) then
      firedOn = i
    end
    steps = i
  end
  T.check(firedOn ~= nil,
    "walking the floor is enough -- the ghost no longer waits on one cell "
    .. "nobody stands on")
  T.check(firedOn and firedOn > 1,
    "but not on the step you arrive on: the stairs get a moment's grace")

  -- and only ever once, however far you wander afterwards
  local again = false
  for i = 1, 12 do
    if tower.onStep(game(), nil, 4, 8 + (i % 4)) then again = true end
  end
  T.check(not again, "and only once, however long you stay up there")

  -- the Scope is the rumour's own condition and still gates it
  T.check(not tower.onStep(gameWithScope(), nil, 5, 9),
    "with the SILPH SCOPE in the bag it does not happen at all")

  -- the house keeps its own door, and gains one
  local bills = D.maps.BILLS_HOUSE
  T.eq(bills.warps[1].destMap, "ROUTE_25",
    "the first exit is the one the dataset shipped, not a restated guess")
  T.eq(bills.warps[2].destMap, "ROUTE_25", "and so is the second")

  -- EVERY corner is the passage, because one unmarked cell in a room is a
  -- coin flip on whether anybody ever stands there
  local billsView = Map.new(bills, D.tilesets.OVERWORLD)
  local passages, seen = {}, {}
  for i = 3, #bills.warps do
    local w = bills.warps[i]
    T.eq(w.destMap, GARDEN, "every warp this mod adds leads to the garden")
    T.check(billsView:isWalkableCell(w.x, w.y),
      "and sits on a cell the player can walk onto")
    local key = w.x .. "," .. w.y
    T.check(not seen[key], "with no two of them on the same cell")
    seen[key] = true
    T.check(not (w.x == bills.warps[1].x and w.y == bills.warps[1].y),
      "and never on top of the door out")
    passages[#passages + 1] = w
  end
  T.check(#passages > 1,
    "there is more than one way in -- walk into A corner, not THE corner")

  -- and the way back names the warp it came in by
  for _, back in ipairs(D.maps[GARDEN].warps or {}) do
    T.eq(back.destWarp, 3,
      "the garden sends you back to the first of them, never into a wall")
  end

  -- STRENGTH is a party move, not a bag item (0.2.0 asked for HM_STRENGTH,
  -- an item id no Gen 1 dataset has, so the truck never moved for anyone)
  local dock = MapScripts.get("VERMILION_DOCK")
  T.check(dock and dock.onInteract, "the dock still has an onInteract")
  local strong = { { species = "GASTLY", level = 20, hp = 30, maxHp = 30,
                     moves = { { id = "STRENGTH" } } } }
  T.check(dock.onInteract(game(strong), nil, 4, 0),
    "a party that knows STRENGTH moves the truck")
  T.eq(#pushedHere, 2, "and what it uncovers is a battle under a message")
  local weak = { { species = "GASTLY", level = 20, hp = 30, maxHp = 30,
                   moves = { { id = "TACKLE" } } } }
  T.check(dock.onInteract(game(weak), nil, 4, 0),
    "a party that does not is still answered")
  T.eq(#pushedHere, 1, "with the refusal alone, and no battle")

  -- walking into the garden is what proves that rumour: without it the kid
  -- keeps asking for BILLS GARDEN and never pays off
  kanto.loader.modSave[ID] = { truck = true, ghost = true, anne = true }
  local garden = MapScripts.get(GARDEN)
  if garden and garden.onEnter then garden.onEnter(game(), {}, "BILLS_HOUSE") end
  T.eq(kanto.loader.modSave[ID].garden, true, "entering the garden is remembered")
  dock.onInteract(game(), nil, 6, 0)
  T.eq(pushedHere[1] and pushedHere[1].kind, "wild",
    "so with the other three proven the kid pays off")

  -- The engine remembers the last outdoor map on the way out of one, and the
  -- garden counts as one. Bill's front door is a LAST_MAP warp, so it must
  -- still lead to the route and not back into the garden.
  do
    local Warp = require("src.world.Warp")
    D.maps.ROUTE_25 = { id = "ROUTE_25", width = 30, height = 9,
      warps = { { x = 45, y = 3, destMap = "BILLS_HOUSE", destWarp = 1 } } }
    T.check(Map.isOutside(D.maps[GARDEN]), "the engine counts the garden as outdoors")

    local g = game()
    local ow = { lastOutdoor = { id = GARDEN, x = 5, y = 11 } }
    g.save.lastOutdoor = ow.lastOutdoor
    local house = MapScripts.get("BILLS_HOUSE")
    if house and house.onEnter then house.onEnter(g, ow, GARDEN) end
    local out, x, y = Warp.destination(D, { destMap = "LAST_MAP", destWarp = 1 },
      ow.lastOutdoor)
    T.eq(out, "ROUTE_25", "the front door still leads outside after the garden")
    T.eq(x .. "," .. y, "45,3", "onto the house's own door")
    T.eq(g.save.lastOutdoor, ow.lastOutdoor, "and the save agrees")

    local route = { id = "CERULEAN_CITY", x = 1, y = 1 }
    ow = { lastOutdoor = route }
    if house and house.onEnter then house.onEnter(game(), ow, "CERULEAN_CITY") end
    T.eq(ow.lastOutdoor, route, "any other last outdoor map is left alone")
  end

  -- RUMOURS: the real START menu, off by default, then switched on
  do
    local StartMenu = require("src.ui.StartMenu")
    local options = kanto.loader.modOptions[ID] or {}
    kanto.loader.modOptions[ID] = options

    local g
    local function row()
      g = game()
      g.save.player.name = "RED"
      for i, item in ipairs(StartMenu.new(g).items) do
        if item.label == "RUMOURS" then return item, i end
      end
    end
    local function read()
      local item = row()
      if not item then return nil end
      item.onSelect()
      return pushedHere[1].pages
    end

    kanto.loader.modSave[ID] = { truck = true }
    T.check(row() == nil, "RUMOURS is off until the player asks: no START row")

    options.rumours = true
    local pages = read()
    -- this dataset has no VERMILION_CITY, so the S.S. ANNE cannot happen in it
    T.eq(pages and #pages, 4, "one page per myth this dataset can make happen")
    T.eq(pages and pages[1][2], "IT WAS TRUE!", "a proven myth is marked")
    T.eq(pages and pages[2][2], "SO THEY SAY.", "an unproven one is not")
    for _, page in ipairs(pages or {}) do
      T.eq(#page, 2, "each rumour is one line and its mark, unwrapped")
    end
    if pages then
      pushedHere[1].onDone()
      T.eq(pushedHere[2] and pushedHere[2].isMenu, true,
        "closing it goes back to the START menu")
    end

    options.ghost = false
    pages = read()
    T.eq(pages and #pages, 3, "a myth switched off is not listed")

    for _, key in ipairs({ "truck", "garden", "kid" }) do options[key] = false end
    T.check(row() == nil, "with nothing to list there is no row")
    kanto.loader.modOptions[ID] = nil
  end

  -- the blackout hangs off onFinish: without it a lost battle leaves the
  -- player walking around with a fainted party
  do
    local finished
    local ow = { partyKnows = function() return {} end,
                 afterBattle = function(_, result, battle)
                   finished = { result = result, battle = battle }
                 end }
    local function loses(label, fire)
      finished = nil
      fire()
      local battle = pushedHere[1]
      if battle and battle.onFinish then battle.onFinish("lose") end
      T.check(finished and finished.result == "lose" and finished.battle == battle,
        label .. ": the overworld hears how the battle ended")
    end

    kanto.loader.modSave[ID] = {}
    loses("truck", function() dock.onInteract(game(), ow, 4, 0) end)
    kanto.loader.modSave[ID] = { ghostSteps = 99 }
    loses("ghost", function() tower.onStep(game(), ow, 5, 9) end)
    kanto.loader.modSave[ID] = { truck = true, ghost = true, garden = true, anne = true }
    loses("kid", function() dock.onInteract(game(), ow, 6, 0) end)
  end

  -- fled or lost, a myth is still there; caught or beaten, it is spent
  do
    local memory
    local function after(key, result, fire)
      memory = { ghostSteps = 99, garden = true, anne = true,
                 truck = key == "kid", ghost = key == "kid" }
      kanto.loader.modSave[ID] = memory
      fire()
      T.eq(memory[key], true, key .. ": remembered while the battle runs")
      pushedHere[1].onFinish(result)
      return memory[key] == true
    end
    for key, fire in pairs({
      truck = function() dock.onInteract(game(strong), nil, 4, 0) end,
      ghost = function() tower.onStep(game(), nil, 5, 9) end,
      kid = function() dock.onInteract(game(), nil, 6, 0) end,
    }) do
      T.check(not after(key, "run", fire), key .. ": running does not spend it")
      T.check(not after(key, "lose", fire), key .. ": nor does blacking out")
      T.check(after(key, "caught", fire), key .. ": catching it does")
      T.check(after(key, "win", fire), key .. ": and so does beating it")
    end
    after("ghost", "run", function() tower.onStep(game(), nil, 5, 9) end)
    T.check(not tower.onStep(game(), nil, 5, 9), "a fled ghost gives some steps of grace")
  end

  -- MAROWAK's cell belongs to the base script even when the ghost is due
  do
    kanto.loader.modSave[ID] = { ghostSteps = 99 }
    local g = game()
    g.data = setmetatable({ text = setmetatable({}, { __index = function() return "..." end }) },
      { __index = D })
    T.check(tower.onStep(g, nil, 10, 16), "MAROWAK's cell answers")
    T.check(not kanto.loader.modSave[ID].ghost, "and it is not our ghost that did")
  end

  -- the ship sails again when boarded and left, which closes the dock
  do
    local city = MapScripts.get("VERMILION_CITY")
    local function sails(memory, from)
      kanto.loader.modSave[ID] = memory
      local g = game()
      g.save.flags = { EVENT_SS_ANNE_LEFT = true, EVENT_BEAT_CHAMPION_RIVAL = true }
      city.onEnter(g, {}, from)
      return not g.save.flags.EVENT_SS_ANNE_LEFT
    end
    T.check(sails({ anne = true }, "ROUTE_6"), "the ship returns while the dock has myths left")
    T.check(not sails({ anne = true }, "VERMILION_DOCK"), "but not as it leaves")
    T.check(not sails({ anne = true, truck = true, kid = true }, "ROUTE_6"),
      "and stays gone once the dock is done")
  end

  -- walking down off the garden's exit has to leave it
  do
    local Warp = require("src.world.Warp")
    local view = Map.new(D.maps[GARDEN], D.tilesets.OVERWORLD)
    for _, w in ipairs(D.maps[GARDEN].warps) do
      T.check(Warp.extraCheck(view, D.field.warpCarpets, w.x, w.y, "down"),
        "the garden's exit fires at the map edge")
    end
    T.eq(D.field.warpCarpets.edgeMaps[1], "SS_ANNE_3F", "the base entry is kept")
    for _, w in ipairs(passages) do
      T.check(w.x == 0 or w.y == 0 or w.x == 7 or w.y == 7,
        "a passage sits on the edge, where a floor warp can fire")
    end

    local options = kanto.loader.modOptions[ID] or {}
    kanto.loader.modOptions[ID] = options
    options.garden = false
    local out, x, y = Warp.destination(D, passages[1])
    T.eq(out .. x .. "," .. y, "BILLS_HOUSE" .. passages[1].x .. "," .. passages[1].y,
      "BILLS GARDEN off: the corner is a corner")
    options.garden = nil
    T.eq(Warp.destination(D, passages[1]), GARDEN, "and on again it is the passage")
  end

  Data.map_scripts = realChains
  MapScripts.invalidate("POKEMON_TOWER_6F")
  MapScripts.invalidate("VERMILION_DOCK")
  kanto.release()
end

-- ------- the A press on the truck and on the kid reaches THIS mod
--
-- This is the bug that made both of them unreadable, and it was never about
-- the words. OverworldState:interact looks for an NPC on the faced cell
-- first and RETURNS after talking to it
-- (src/world/OverworldController.lua:2151-2178); the map script's
-- onInteract is thirty lines further down. The truck and the kid ARE
-- objects, so every line either of them was written to say sat in a function
-- the engine had no reason to call, and the player got the vanilla talk path
-- looking up a TEXT_* id these objects do not carry.
--
-- The seam is `world.talk`, raised before the map's text tables get it. What
-- is asserted is the thing that was wrong: OURS are answered here and next()
-- is not called, and everybody else's object still falls through.
do
  local Runtime = require("src.mods.Runtime")
  -- a game of its own: fakeGame builds a real PIDGEY, and CI's fixture has
  -- three species, none of them that one
  local said = {}
  run.loader.game = {
    data = Data,
    save = { player = {}, inventory = {}, flags = {},
             pokedex = { seen = {}, owned = {} }, modData = {},
             party = { { species = next(Data.pokemon), level = 5,
                         hp = 20, maxHp = 20, moves = {} } } },
    stack = { push = function(_, st) said[#said + 1] = st end,
              pop = function() end },
  }

  local fellThrough
  local function fallback() fellThrough = true end

  for _, name in ipairs({ "CHILDHOOD_MYTHS_KID", "CHILDHOOD_MYTHS_TRUCK" }) do
    fellThrough = false
    said = {}
    Runtime.call("world.talk", fallback, {}, { name = name })
    T.check(not fellThrough,
      name .. " is answered by this mod, not by the text tables it has no id in")
    T.check(#said > 0, "and something is actually said")
  end

  store.kid, store.truck = false, false
  for _, name in ipairs({ "CHILDHOOD_MYTHS_KID", "CHILDHOOD_MYTHS_TRUCK" }) do
    fellThrough, said = false, {}
    Runtime.call("world.talk", fallback, {}, { name = name })
    T.check(not fellThrough and #said == 0,
      name .. " switched off is silent, not a missing text id")
  end
  store.kid, store.truck = nil, nil

  fellThrough = false
  Runtime.call("world.talk", fallback, {}, { name = "A_VANILLA_NPC" })
  T.check(fellThrough, "anyone else's object talks exactly the way it did")

  fellThrough = false
  Runtime.call("world.talk", fallback, {}, nil)
  T.check(fellThrough, "and a talk with no object at all is not ours to answer")

  run.loader.game = nil
end

-- ------- the lib files load through the loader, or the mod says so
do
  local function slurp(relative)
    local f = assert(io.open(DIR .. "/" .. relative, "rb"), relative)
    local body = f:read("*a")
    f:close()
    return body
  end

  local files = { ["main.lua"] = slurp("main.lua"),
                  ["manifest.json"] = slurp("manifest.json") }
  local libs = {}
  for name in files["main.lua"]:gmatch('lib%("([%w_]+)"%)') do
    libs[#libs + 1] = "lib/" .. name .. ".lua"
    files[libs[#libs]] = slurp(libs[#libs])
  end
  T.check(#libs > 0, "main.lua loads its lib files")

  -- `require` never resolves a mod's own file in game
  for path, body in pairs(files) do
    for name in body:gmatch('require[%s%(,]*["\']([^"\']+)') do
      T.check(name:find("^src%.") ~= nil, path .. " requires an engine module: " .. name)
    end
  end

  local function bootWithout(missing)
    local mounted = {}
    for path, body in pairs(files) do
      if path ~= missing then mounted["mods/" .. ID .. "/" .. path] = body end
    end
    SaveData.loadOptions = function(fs)
      local opts = realLoadOptions(fs)
      opts.mods = opts.mods or {}
      opts.mods[ID] = true
      return opts
    end
    local boot = T.sdk.loadMod("mods/" .. ID,
      { data = freshData(), fs = T.sdk.memfs(mounted) })
    SaveData.loadOptions = realLoadOptions
    boot.release()
    return boot
  end

  T.eq(#bootWithout(nil).errors, 0, "the shipped files alone load clean")
  for _, path in ipairs(libs) do
    local errors = bootWithout(path).errors
    T.check(#errors > 0, "without " .. path .. " the load fails loudly")
  end
end

run.release()
T.finish("childhood_myths_are_real")
