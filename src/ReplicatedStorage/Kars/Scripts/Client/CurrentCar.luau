--[[
	CurrentCar.luau

	Shared state module to store the current car being controlled.
]]

local CurrentCar = {
	car = nil :: Model?,
	chassis = nil :: BasePart?,
	engine = nil :: Instance?,
	inputs = nil :: Instance?,
	driverSeat = nil :: Seat?,
}

function CurrentCar.set(car: Model?)
	if car then
		CurrentCar.car = car
		CurrentCar.chassis = car:FindFirstChild("Chassis")
		CurrentCar.engine = car:FindFirstChild("Engine")
		CurrentCar.inputs = car:FindFirstChild("Inputs")
		CurrentCar.driverSeat = car:FindFirstChild("DriverSeat")
	else
		CurrentCar.car = nil
		CurrentCar.chassis = nil
		CurrentCar.engine = nil
		CurrentCar.inputs = nil
		CurrentCar.driverSeat = nil
	end
end

function CurrentCar.get(): Model?
	return CurrentCar.car
end

return CurrentCar
