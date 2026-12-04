-- OutilsChamp (SERVEUR) : petites aides partagées par tout ce qui se pose sur un champ
-- (œufs, arbres, arroseurs).

local champs = workspace:WaitForChild("Champs")

local OutilsChamp = {}

OutilsChamp.MARGE_BORD = 2.5  -- studs depuis le bord du champ
OutilsChamp.DISTANCE_MAX = 40 -- le joueur doit être assez près de l'endroit visé

-- Le champ du joueur (ou nil)
function OutilsChamp.champDe(joueur)
	for _, champ in champs:GetChildren() do
		if champ:GetAttribute("Proprietaire") == joueur.UserId then
			return champ
		end
	end
end

-- Un dossier rangé dans le champ ("Oeufs", "Arbres", "Arroseurs"), créé s'il manque
function OutilsChamp.dossier(champ, nom)
	local dossier = champ:FindFirstChild(nom)
	if not dossier then
		dossier = Instance.new("Folder")
		dossier.Name = nom
		dossier.Parent = champ
	end
	return dossier
end

-- Vérifie qu'une position visée est sur le champ du joueur et près de lui.
-- Renvoie (champ, position relative au centre du sol) ou nil.
function OutilsChamp.positionSurChamp(joueur, position)
	local champ = OutilsChamp.champDe(joueur)
	if not champ then return nil end
	local sol = champ.Sol
	local relatif = position - sol.Position
	local demi = sol.Size.X / 2 - OutilsChamp.MARGE_BORD
	if math.abs(relatif.X) > demi or math.abs(relatif.Z) > demi then return nil end
	local racine = joueur.Character and joueur.Character:FindFirstChild("HumanoidRootPart")
	if not racine or (racine.Position - position).Magnitude > OutilsChamp.DISTANCE_MAX then return nil end
	return champ, relatif
end

-- true si un objet de rayon "rayon" posé à "relatif" toucherait un objet déjà posé.
-- Chaque objet posé porte un attribut "Rayon" (place qu'il prend au sol).
function OutilsChamp.tropProche(champ, relatif, rayon)
	local centre = Vector2.new(relatif.X, relatif.Z)
	for _, nom in { "Oeufs", "Arbres", "Arroseurs" } do
		local dossier = champ:FindFirstChild(nom)
		for _, objet in dossier and dossier:GetChildren() or {} do
			local p = objet:GetPivot().Position - champ.Sol.Position
			if (Vector2.new(p.X, p.Z) - centre).Magnitude < rayon + (objet:GetAttribute("Rayon") or 0) then
				return true
			end
		end
	end
	return false
end

-- "1:05", "12:00", "1:00:00"
function OutilsChamp.texteTemps(secondes)
	secondes = math.max(0, math.ceil(secondes))
	local h, m, s = secondes // 3600, (secondes % 3600) // 60, secondes % 60
	if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
	return string.format("%d:%02d", m, s)
end

return OutilsChamp
