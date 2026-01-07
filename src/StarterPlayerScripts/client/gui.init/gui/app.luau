print("[App] Loading app module...")

local React = require(game:GetService('ReplicatedStorage').shared.dependencies.ReactLua.React)

print("[App] Loading deadApp...")
local deadApp = require('./dead/deadApp2')
print("[App] Loading drivingApp...")
local drivingApp = require('./driving/drivingApp')
print("[App] Loading menuApp...")
local menuApp = require('./menu/menuApp')
print("[App] Loading trollBackApp...")
local trollBackApp = require('./trollback')
print("[App] Loading winApp...")
local winApp = require('./win/winApp')

print("[App] Loading providers...")
local deadProvider = require('./context/deadProvider')
local drivingProvider = require('./context/drivingProvider')
local menuProvider = require('./context/menuProvider')

print("[App] All modules loaded, creating app function...")

local function app()
	return React.createElement("Frame", {
		Size = UDim2.fromScale(1,1),
		BackgroundTransparency = 1,
		key = 'root'
	}, {
		React.createElement(deadProvider, nil, {
			React.createElement(deadApp),

			React.createElement(menuProvider, nil, {

				React.createElement(drivingProvider, nil, {
					React.createElement(drivingApp)
				}),

				React.createElement(menuApp)
			})

		}),

		-- Troll back button (shows when you get trolled)
		React.createElement(trollBackApp),

		-- Win animation (shows when player wins)
		React.createElement(winApp),
	})
end

print("[App] App module ready!")
return app
