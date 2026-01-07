--!strict
local rs = game:GetService('ReplicatedStorage').shared
local mps = game:GetService('MarketplaceService')
local ps = game:GetService('Players')

local net = require(rs.network)
local devproducts = require(rs.devproducts)
local functions = require('./ProductProvider/functions')

local Provider = {}

type ReceiptInfo = {
	PurchaseId: number,
	PlayerId: number,
	ProductId: number,
	PlaceIdWherePurchased: number,
	CurrencySpent: number,
	CurrencyType: Enum.CurrencyType,
	ProductPurchaseChannel: Enum.ProductPurchaseChannel
}

local function processReceipt(receiptInfo: ReceiptInfo):Enum.ProductPurchaseDecision
	local player = ps:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then return Enum.ProductPurchaseDecision.NotProcessedYet end
	
	local handler = functions[receiptInfo.ProductId]
	local no_errors, success = pcall(handler, player)
	
	if not (no_errors and success) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function Provider:AxisPrepare()
	mps.ProcessReceipt = processReceipt
	
	mps.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
		if not wasPurchased then return end

		local handler = functions[passId]
		if not handler then
			warn("[ProductProvider] No handler for passId: " .. passId)
			return
		end

		local no_errors, success = pcall(handler, player)
	end)
	
	net.prompt_donation.OnServerEvent:Connect(function(player, passName)
		mps:PromptGamePassPurchase(player, devproducts[passName])
	end)
end

function Provider:AxisStarted()
end

return Provider
