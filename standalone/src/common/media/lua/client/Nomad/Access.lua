-- Selected doors are native interaction targets, never arbitrary points near a car.
local Access = {}
local rear = {DoorRear=true, DoorRearLeft=true, DoorRearRight=true,
    TrunkDoor=true, TrunkDoorOpened=true, TruckBed=true, TrailerTrunk=true}
local function route(vehicle, player)
    if player:getVehicle() then
        local seat = vehicle:getSeat(player)
        if seat < 0 or vehicle:getCharacter(seat) ~= player or vehicle:isExitBlocked(player,seat) then
            return nil,"blocked_seat"
        end
        return "seat" .. seat
    end
    local part = vehicle:getUseablePart(player)
    if part then
        local name = part:getId()
        local door = part:getDoor()
        if rear[name] or (door and name ~= "EngineDoor" and name ~= "Hood"
            and (name:find("Door",1,true) or name:find("Hatch",1,true))) then
            if (door and door:isLocked() and not door:isOpen())
                or (rear[name] and vehicle:isTrunkLocked()) then return nil,"locked" end
            return name
        end
    end
    -- A custom passenger door may have no Door prefix or usable-part callback.
    for i=0,vehicle:getMaxPassengers()-1 do
        local entry = vehicle:getPassengerDoor(i)
        local area = entry and entry:getArea()
        if area and vehicle:isInArea(area,player) and not vehicle:isEnterBlocked(player,i) then
            local door = entry:getDoor()
            if door and (door:isOpen() or not door:isLocked()) then return entry:getId() end
        end
    end
    -- Doorless trailers can expose only a cargo interaction area.
    if vehicle:getMaxPassengers()==0 and not vehicle:isTrunkLocked() and not vehicle:isAnyDoorLocked() then
        for i=0,vehicle:getPartCount()-1 do
            local cargo = vehicle:getPartByIndex(i)
            local area = cargo:getArea()
            if area and cargo:getItemContainer() and vehicle:isInArea(area,player) then
                return cargo:getId()
            end
        end
    end
    return nil,"door_required"
end

function Access.check(vehicle,player,dismountedSeat)
    local dx, dy = player:getX()-vehicle:getX(), player:getY()-vehicle:getY()
    if dx*dx+dy*dy > 144 then return nil,"too_far" end
    local tow = vehicle:getVehicleTowedBy()
    -- Match ISExitVehicle. Parked heavy vehicles can report slight physics drift.
    if not vehicle:isStopped() or (tow and not tow:isStopped()) then return nil,"vehicle_moving" end
    for seat=0,vehicle:getMaxPassengers()-1 do
        local occupant = vehicle:getCharacter(seat)
        if occupant and occupant ~= player then return nil,"occupied" end
    end
    if dismountedSeat then
        -- The native exit may leave the player facing away from the door.
        -- Require the original seat's real world-space exit, even with no hatch.
        local outside=vehicle:getPassengerPosition(dismountedSeat,"outside")
        local doorPart=vehicle:getPassengerDoor(dismountedSeat)
        local door=doorPart and doorPart:getDoor()
        if door and door:isLocked() and not door:isOpen() then return nil,"locked" end
        if outside then
            local at=vehicle:getPassengerPositionWorldPos(outside,Vector3f.new())
            if player:DistToSquared(at:x(),at:y())<=1 then return "seat" .. dismountedSeat end
        end
    end
    return route(vehicle,player)
end

-- Only dynamic obstructions can have clear ground immediately beyond them.
local function obstruction(square,player)
    if not square:TreatAsSolidFloor() then return "floor" end
    if square:getFire() then return "fire" end
    if square:isWaterSquare() then return "water" end
    if square:getVehicleContainer() then return "vehicle" end
    if not square:isFree(false) then return "solid" end
    local all = square:getMovingObjects()
    for i=0,all:size()-1 do
        if all:get(i) ~= player then return "occupied" end
    end
end
local steps = {{0,-1},{1,0},{0,1},{-1,0}}
function Access.landing(square,player,plan)
    local room=square:getRoom()
    if plan and (not room or room:getName()~=plan.room) then return nil,"room" end
    local why=obstruction(square,player)
    if not why then return square end
    -- Breadth first, nearest clear tile first. Limit interior corrections to
    -- one step. Outside, check at most 40 neighbours, never crossing a wall.
    local limit=plan and 1 or 4
    local queue={{tile=square,depth=0}}
    local seen={[square]=true}
    local cell=getCell()
    local head=1
    while head<=#queue do
        local node=queue[head]
        head=head+1
        local from=node.tile
        for _,step in ipairs(steps) do
            local tile=cell:getGridSquare(from:getX()+step[1],from:getY()+step[2],from:getZ())
            if tile and not seen[tile] and tile:getRoom()==room
                and not from:isSomethingTo(tile) and not from:isBlockedTo(tile) then
                seen[tile]=true
                local reason=obstruction(tile,player)
                if not reason then return tile,why end
                if node.depth+1<limit and (reason=="vehicle" or reason=="occupied") then
                    queue[#queue+1]={tile=tile,depth=node.depth+1}
                end
            end
        end
    end
    return nil,why
end
return Access
