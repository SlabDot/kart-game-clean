local rs = game:GetService('ReplicatedStorage').shared
local React = require(rs.dependencies.ReactLua.React)

return {
	dead = React.createContext(false),
	driving = React.createContext(false),
	menu = React.createContext({
		menu = 0,
		setMenu = function(number: number) return number end
	}),
}