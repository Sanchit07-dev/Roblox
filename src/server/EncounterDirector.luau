--!strict
local Entity = require(script.Parent.EntityController)
local Director = {}

function Director.start(parent: Instance, survival: any, hiding: any, settings: any)
	local active: any = nil
	local mode: string? = nil
	local level = 0
	local retryAt = 0

	return {
		begin = function(kind: string, threatLevel: number)
			mode, level, retryAt = kind, threatLevel, 0
		end,
		step = function(now: number, deadline: number)
			local retreat = now >= deadline - settings.Retreat
			if active and not active.step(now, retreat) then active = nil end
			if mode and not active and not retreat and now >= retryAt then
				active = Entity.spawn(parent, survival, hiding, now, mode, level)
				retryAt = now + 1.25
			end
		end,
		stop = function()
			if active then active.destroy() end
			active, mode = nil, nil
		end,
	}
end

return Director
