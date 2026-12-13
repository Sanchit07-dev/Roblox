--!strict
local Building = require("../src/shared/BuildingConfig")
local Catalog = require("../src/shared/AnomalyCatalog")
local Anomaly = require("../src/shared/AnomalyConfig")
local Round = require("../src/server/RoundManager")

local idSet = {}
local reward = { Normal = 15 }
for _, behavior in ipairs(Catalog.Behaviors) do
	assert(not idSet[behavior.id] and behavior.weight > 0, "Each behavior needs a unique ID and a positive weight")
	idSet[behavior.id] = true
	local room = Building.ById[behavior.room]
	assert(room and Anomaly.Categories[behavior.category])
	local key = Catalog.key(behavior.room, behavior.category)
	local roomId, category = Catalog.decode(key)
	assert(roomId == behavior.room and category == behavior.category)
	assert(Catalog.reportKey(roomId, category, 12, Building.isAccessible) == key)
	reward[key] = Anomaly.Categories[category].evidenceReward
end
assert(#Building.Zones == 6 and #Catalog.Behaviors == 19)
assert(assert(Building.roomAt(-3,3)).id == "Reception")
assert(assert(Building.roomAt(0,-180)).id == "MainCorridor")
assert(Building.roomAt(80,-80) == nil)
local hall = Building.ById.MainCorridor
local layout = Building.Layout
for _, zone in ipairs(Building.Zones) do
	if zone.side ~= 0 then
		assert(math.abs(zone.x) - zone.width/2 == hall.width/2, "Wing must share a corridor wall")
		assert(math.abs(zone.z-hall.z)+zone.depth/2 < hall.depth/2, "Wing must fit along corridor")
		assert(layout.DoorWidth < zone.depth and layout.DoorHeight < layout.Height)
		assert(assert(Building.roomAt(zone.x,zone.z)).id == zone.id)
	end
end
local acceptedRooms = {}
local difficulties = {}
for shift = 1, 12 do
	for draw = 0, 199 do
		local selected = assert(Catalog.pick(shift,draw/199,Building.isAccessible))
		assert(shift >= selected.minShift and Building.isAccessible(selected.room,shift))
		assert(shift > 2 or selected.difficulty == "Easy")
		assert(shift > 5 or selected.difficulty ~= "Hard")
		assert(shift < 6 or selected.difficulty ~= "Easy")
		acceptedRooms[selected.room] = true
		difficulties[selected.difficulty] = true
	end
end
for _, zone in ipairs(Building.Zones) do assert(acceptedRooms[zone.id]) end
assert(difficulties.Easy and difficulties.Medium and difficulties.Hard)
assert(Catalog.reportKey(nil,"Normal",1,Building.isAccessible) == "Normal")
assert(Catalog.reportKey("Reception","Normal",1,Building.isAccessible) == nil)
assert(Catalog.reportKey("Room13","FurnitureShift",4,Building.isAccessible) == nil)
assert(Catalog.reportKey("Room13","FurnitureShift",5,Building.isAccessible) ~= nil)
assert(Catalog.reportKey("Reception","MissingObject",7,Building.isAccessible) == nil)
assert(Catalog.reportKey({},"TerminalError",7,Building.isAccessible) == nil)

local r = Round.new(Anomaly.Settings,reward)
local answer = Catalog.key("StorageRoom","FurnitureShift")
local function choose() return answer end
for user = 1, 4 do Round.connect(r,user) end
assert(Round.advance(r,10,choose))
assert(Round.snapshot(r,1,10).orienting and Round.secondsRemaining(r,10) == 30)
assert(not Round.advance(r,39,choose))
assert(Round.advance(r,40,choose))
assert(Round.secondsRemaining(r,40) == 75)
for _, suspect in ipairs({answer, Catalog.key("BreakRoom","FurnitureShift"), Catalog.key("StorageRoom","MissingObject"), "Normal"}) do
	local user = if suspect == answer then 1 elseif suspect == "Normal" then 4 elseif suspect:find("BreakRoom",1,true) then 2 else 3
	assert(Round.fileReport(r,user,1,suspect,43,nil) == nil)
	assert(Round.fileReport(r,user,1,suspect,43.1,nil) ~= nil)
	assert(Round.snapshot(r,user,43).answer == nil)
end
assert(Round.advance(r,44,choose))
assert(Round.snapshot(r,1,44).answer == answer)
assert(r.evidence[1] == 20 and r.evidence[2] == 0 and r.evidence[3] == 0 and r.evidence[4] == 0)
assert(r.team and r.team.correct == 1 and r.team.incorrect == 3)
print("Building layout, 19 behaviors, weighted difficulty, room access, 30/75-second timing, and composite scoring passed")
