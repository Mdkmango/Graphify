-- SuiviPets (côté joueur)
-- Fait suivre chaque pet (de tous les joueurs) derrière son propriétaire, en sautillant un peu.
-- Les modèles sont créés par le serveur (PetsJoueurs) ; ici on ne fait que les déplacer à l'écran.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local dossier = workspace:WaitForChild("PetsSuivants")

-- où se met chaque pet par rapport au joueur : derrière, à gauche puis à droite.
-- Les gros pets se mettent plus loin pour ne pas rentrer dans le joueur.
local COTES = { -1, 1, 0 }
local tailles = {} -- [modèle] = taille de sa boîte (calculée une fois)
local function place(modele)
	local taille = tailles[modele]
	if not taille then
		taille = select(2, modele:GetBoundingBox())
		tailles[modele] = taille
	end
	local cote = COTES[modele:GetAttribute("Place") or 1] or 0
	local ecart = 1.5 + math.max(taille.X, taille.Z) / 2
	return Vector3.new(cote * ecart, 0, 1.5 + ecart + (cote == 0 and 3 or 0))
end

local parametres = RaycastParams.new()
parametres.FilterType = Enum.RaycastFilterType.Exclude

local positions = {} -- [modèle] = CFrame actuel (pour le mouvement doux)

RunService.RenderStepped:Connect(function(dt)
	local exclus = { dossier }
	for _, j in Players:GetPlayers() do
		if j.Character then table.insert(exclus, j.Character) end
	end
	parametres.FilterDescendantsInstances = exclus

	local temps = os.clock()
	for _, modele in dossier:GetChildren() do
		local proprietaire = Players:GetPlayerByUserId(modele:GetAttribute("Proprietaire") or 0)
		local racine = proprietaire and proprietaire.Character and proprietaire.Character:FindFirstChild("HumanoidRootPart")
		if racine then
			local cible = racine.CFrame * CFrame.new(place(modele))
			-- on pose le pet sur le sol sous sa place
			local sol = workspace:Raycast(cible.Position + Vector3.new(0, 4, 0), Vector3.new(0, -20, 0), parametres)
			local y = sol and sol.Position.Y or (racine.Position.Y - 3)
			local enMouvement = racine.AssemblyLinearVelocity.Magnitude > 1
			local saut = enMouvement and math.abs(math.sin(temps * 10 + (modele:GetAttribute("Place") or 1))) * 0.8 or 0
			local _, angleY = racine.CFrame:ToOrientation()
			local voulu = CFrame.new(cible.Position.X, y + saut, cible.Position.Z) * CFrame.Angles(0, angleY, 0)

			local actuel = positions[modele] or voulu
			if (actuel.Position - voulu.Position).Magnitude > 40 then actuel = voulu end -- téléporté : on suit direct
			actuel = actuel:Lerp(voulu, math.min(1, dt * 8))
			positions[modele] = actuel
			modele:PivotTo(actuel)
		end
	end
	for modele in positions do
		if not modele.Parent then positions[modele] = nil tailles[modele] = nil end
	end
end)
