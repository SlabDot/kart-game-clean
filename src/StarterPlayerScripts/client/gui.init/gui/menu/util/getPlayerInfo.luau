local ps = game:GetService('Players')
local rs = game:GetService('ReplicatedStorage').shared
local Promise = require(rs.dependencies["promise-types"])

export type PlayerLike = {
	UserId: number,
	DisplayName: string
}

export type PlayerInfo = {
	UserId: number,
	DisplayName: string,
	Image: string
}

local player_cache: {[number]: PlayerInfo} = {
	[11075] = {
		UserId = 11075,
		DisplayName = 'nobody',
		Image = 'rbxthumb://type=AvatarHeadShot&id=11075&w=150&h=150'
	}
}

local function getPlayerInfo(plr: PlayerLike?): Promise.TypedPromise<PlayerInfo>
	plr = plr or {UserId = 11075, DisplayName = 'nobody'}
	
	return Promise.new(function(resolve)
		local id = plr.UserId
		local t: PlayerInfo? = player_cache[id]

		if not t then
			t = {
				UserId = id,
				DisplayName = plr.DisplayName,
				Image = player_cache[11075].Image
			}

			local ss, img = pcall(ps.GetUserThumbnailAsync, ps, id, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
			if ss then
				t.Image = img
				player_cache[id] = t
			end
		end

		resolve(t)
	end)
end

return getPlayerInfo