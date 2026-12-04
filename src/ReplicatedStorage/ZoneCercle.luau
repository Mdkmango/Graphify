-- ZoneCercle (côté joueur) : les cercles au sol devant le Sell et les boutiques.
-- zoneCercle(cercle, changer) appelle changer(true) quand le joueur marche sur le cercle,
-- et changer(false) quand il en sort.

local Players = game:GetService("Players")

return function(cercle, changer)
	task.spawn(function()
		local joueur = Players.LocalPlayer
		local rayon = cercle.Size.Y / 2 -- cylindre couché : Y = diamètre
		local dedans = false
		-- shortcut: on teste la distance 5 fois par seconde, pas de Touched (plus fiable quand on saute ou se téléporte)
		while cercle.Parent do
			task.wait(0.2)
			local racine = joueur.Character and joueur.Character:FindFirstChild("HumanoidRootPart")
			local ecart = racine and (racine.Position - cercle.Position)
			local dessus = ecart ~= nil and Vector2.new(ecart.X, ecart.Z).Magnitude <= rayon and math.abs(ecart.Y) < 8
			if dessus ~= dedans then
				dedans = dessus
				changer(dessus)
			end
		end
	end)
end
