if isServer() then return end

-- In 42.23.0 IsoPlayer.canClimbOverWall dereferences the adjacent square's
-- haveRoof field without checking it exists. RV teleports can expose an
-- incomplete world grid for a few frames. Only guard that prompt's unsafe
-- building/adjacent-square state; delegate all normal climbing to vanilla.
local version = tostring(getCore():getVersion())
if version ~= "42.23.0" and string.sub(version, 1, 8) ~= "42.23.0 " then return end

require "ISUI/ISButtonPrompt"
if not ISButtonPrompt or not ISButtonPrompt.testClimbThroughButtonAction or
        ISButtonPrompt.rvInteriorAdjacentSquareGuard then return end

local previous = ISButtonPrompt.testClimbThroughButtonAction
ISButtonPrompt.testClimbThroughButtonAction = function(self, dir)
    if dir then
        local player = getSpecificPlayer(self.player)
        local square = player and player:getCurrentSquare()
        if square and square:getBuilding() and not square:getAdjacentSquare(dir) then
            return
        end
    end
    return previous(self, dir)
end
ISButtonPrompt.rvInteriorAdjacentSquareGuard = true
