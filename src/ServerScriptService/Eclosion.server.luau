-- Eclosion (SERVEUR)
-- 1) Le joueur pose un œuf de son inventaire sur SON champ (tout est vérifié ici).
-- 2) L'œuf affiche un compte à rebours. À la fin : "Ready!" et un bouton "Hatch".
-- 3) Quand il appuie, on tire le pet (au moment de l'éclosion) et on lance l'animation chez lui.
-- Les œufs posés sont sauvegardés (position sur le champ + heure de fin) : le temps
-- continue de passer même quand le joueur est déconnecté.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Economie = require(script.Parent.Economie)
local OutilsChamp = require(script.Parent.OutilsChamp)
local Skip = require(script.Parent.Skip)
local DonneesPets = require(ReplicatedStorage.DonneesPets)
local messageJoueur = ReplicatedStorage:WaitForChild("MessageJoueur")
local modelesOeufs = ReplicatedStorage.Modeles.Oeufs
local champs = workspace:WaitForChild("Champs")

local MAX_OEUFS_POSES = 8    -- par champ
local RAYON_OEUF = 1.75      -- place prise au sol par un œuf (deux œufs : 3.5 studs d'écart)
local MARGE_BORD = 2.5       -- studs depuis le bord du champ
local DISTANCE_MAX = 40      -- le joueur doit être assez près de l'endroit visé

local placer = Instance.new("RemoteEvent")
placer.Name = "PlacerOeuf"
placer.Parent = ReplicatedStorage

-- envoyé au joueur pour l'animation d'éclosion : (œuf, pet, taille, poids)
local oeufOuvert = Instance.new("RemoteEvent")
oeufOuvert.Name = "OeufOuvert"
oeufOuvert.Parent = ReplicatedStorage

local function champDe(joueur)
	for _, champ in champs:GetChildren() do
		if champ:GetAttribute("Proprietaire") == joueur.UserId then
			return champ
		end
	end
end

local function dossierOeufs(champ)
	local dossier = champ:FindFirstChild("Oeufs")
	if not dossier then
		dossier = Instance.new("Folder")
		dossier.Name = "Oeufs"
		dossier.Parent = champ
	end
	return dossier
end

local function texteTemps(secondes)
	secondes = math.max(0, math.ceil(secondes))
	local h, m, s = secondes // 3600, (secondes % 3600) // 60, secondes % 60
	if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
	return string.format("%d:%02d", m, s)
end

local enCours = {} -- une éclosion à la fois par joueur (le temps de l'animation)

local function eclore(joueur, modele)
	if modele:GetAttribute("Proprietaire") ~= joueur.UserId then
		messageJoueur:FireClient(joueur, "This isn't your egg!")
		return
	end
	if os.time() < modele:GetAttribute("Fin") or enCours[joueur] then return end
	local d = Economie.donnees(joueur)
	if not d then return end

	-- retirer l'œuf des données (s'il n'y est plus, c'est qu'il a déjà éclos)
	local index
	for i, entree in d.oeufsPoses do
		if entree.id == modele:GetAttribute("Id") then index = i break end
	end
	if not index then return end
	enCours[joueur] = true
	local entree = table.remove(d.oeufsPoses, index)
	modele:Destroy()

	local oeuf = DonneesPets.oeuf(entree.nom)
	local nomPet = DonneesPets.tirerPet(oeuf)
	local taille = DonneesPets.tirerFacteurTaille()
	local poids = DonneesPets.pet(nomPet).poids * taille ^ 3 -- le poids suit le volume
	Economie.ajouterPet(joueur, nomPet, taille)
	oeufOuvert:FireClient(joueur, oeuf.nom, nomPet, taille, poids)

	task.wait(3) -- durée de l'animation chez le joueur
	enCours[joueur] = nil
end

-- Fait apparaître le modèle d'un œuf posé, avec son compte à rebours et son bouton
local function creerOeufPose(joueur, champ, entree)
	local sol = champ.Sol
	local modele = modelesOeufs[entree.nom]:Clone()
	local position = sol.Position + Vector3.new(entree.x, sol.Size.Y / 2, entree.z)
	modele:PivotTo(CFrame.new(position) * CFrame.Angles(0, entree.angle or 0, 0))
	modele:SetAttribute("Id", entree.id)
	modele:SetAttribute("Proprietaire", joueur.UserId)
	modele:SetAttribute("Fin", entree.fin)
	modele:SetAttribute("Rayon", RAYON_OEUF)

	local _, taille = modele:GetBoundingBox()
	local panneau = Instance.new("BillboardGui")
	panneau.Name = "Minuteur"
	panneau.Size = UDim2.fromOffset(150, 44)
	panneau.StudsOffsetWorldSpace = Vector3.new(0, taille.Y + 1, 0)
	panneau.MaxDistance = 80
	panneau.Adornee = modele.PrimaryPart
	panneau.Parent = modele
	local titre = Instance.new("TextLabel")
	titre.Name = "Titre"
	titre.Size = UDim2.new(1, 0, 0.5, 0)
	titre.BackgroundTransparency = 1
	titre.Font = Enum.Font.FredokaOne
	titre.TextScaled = true
	titre.TextColor3 = Color3.new(1, 1, 1)
	titre.TextStrokeTransparency = 0.3
	titre.Text = entree.nom
	titre.Parent = panneau
	local temps = titre:Clone()
	temps.Name = "Temps"
	temps.Position = UDim2.fromScale(0, 0.5)
	temps.TextColor3 = Color3.fromRGB(255, 235, 150)
	temps.Text = texteTemps(entree.fin - os.time())
	temps.Parent = panneau

	local bouton = Instance.new("ProximityPrompt")
	bouton.Name = "Eclore"
	bouton.ActionText = "Hatch"
	bouton.ObjectText = entree.nom
	bouton.HoldDuration = 0.5
	bouton.MaxActivationDistance = 10
	bouton.RequiresLineOfSight = false
	bouton.Enabled = os.time() >= entree.fin
	bouton.Parent = modele.PrimaryPart
	bouton.Triggered:Connect(function(qui)
		eclore(qui, modele)
	end)

	-- Skip (Robux) : l'œuf est prêt tout de suite. Retiré quand il est prêt (boucle du bas).
	if os.time() < entree.fin then
		local skip = Instance.new("ProximityPrompt")
		skip.Name = "Passer"
		skip.ObjectText = "Hatch now"
		skip.HoldDuration = 0.5
		skip.MaxActivationDistance = 10
		skip.RequiresLineOfSight = false
		skip.Parent = modele.PrimaryPart
		skip.Triggered:Connect(function(qui)
			if qui.UserId ~= modele:GetAttribute("Proprietaire") then return end
			Skip.demander(qui, modele:GetAttribute("Fin") - os.time(), function()
				local d = Economie.donnees(qui)
				for _, e in d and d.oeufsPoses or {} do
					if e.id == modele:GetAttribute("Id") and e.fin > os.time() then -- encore posé et pas prêt
						e.fin = os.time()
						modele:SetAttribute("Fin", e.fin)
						messageJoueur:FireClient(qui, "Skipped! Your <b>" .. e.nom .. "</b> is ready to hatch.")
						return true
					end
				end
				return false
			end)
		end)
	end

	modele.Parent = dossierOeufs(champ)
end

---------------------------------------------------------------- poser un œuf

placer.OnServerEvent:Connect(function(joueur, nom, position)
	if typeof(nom) ~= "string" or typeof(position) ~= "Vector3" then return end
	local oeuf = DonneesPets.oeuf(nom)
	local d = Economie.donnees(joueur)
	if not oeuf or not d then return end

	local champ = champDe(joueur)
	if not champ then return end
	local sol = champ.Sol
	local relatif = position - sol.Position
	local demi = sol.Size.X / 2 - MARGE_BORD
	if math.abs(relatif.X) > demi or math.abs(relatif.Z) > demi then
		messageJoueur:FireClient(joueur, '<font color="#ff7070">Place it on your own plot!</font>')
		return
	end
	local racine = joueur.Character and joueur.Character:FindFirstChild("HumanoidRootPart")
	if not racine or (racine.Position - position).Magnitude > DISTANCE_MAX then return end

	if #d.oeufsPoses >= MAX_OEUFS_POSES then
		messageJoueur:FireClient(joueur, '<font color="#ff7070">Your plot is full of eggs! (max ' .. MAX_OEUFS_POSES .. ')</font>')
		return
	end
	if OutilsChamp.tropProche(champ, relatif, RAYON_OEUF) then
		messageJoueur:FireClient(joueur, '<font color="#ff7070">Too close to something else!</font>')
		return
	end

	if not Economie.retirerUn(joueur, "oeufs", nom) then return end -- il n'a pas cet œuf
	local entree = {
		id = HttpService:GenerateGUID(false),
		nom = nom,
		x = relatif.X,
		z = relatif.Z,
		angle = math.random() * math.pi * 2,
		fin = os.time() + oeuf.duree,
	}
	table.insert(d.oeufsPoses, entree)
	creerOeufPose(joueur, champ, entree)
	messageJoueur:FireClient(joueur, "Egg placed! It will hatch in <b>" .. texteTemps(oeuf.duree) .. "</b>.")
end)

---------------------------------------------------------------- arrivée / départ

-- À l'arrivée : on remet ses œufs posés sur son nouveau champ
Economie.quandCharge(function(joueur)
	local champ
	for _ = 1, 30 do -- le champ est attribué par GestionChamps, on l'attend un peu
		champ = champDe(joueur)
		if champ or not joueur.Parent then break end
		task.wait(0.5)
	end
	local d = Economie.donnees(joueur)
	if not champ or not d then return end
	for _, entree in d.oeufsPoses do
		creerOeufPose(joueur, champ, entree)
	end
end)

-- Au départ : on enlève ses œufs du champ (ils restent dans sa sauvegarde)
Players.PlayerRemoving:Connect(function(joueur)
	for _, champ in champs:GetChildren() do
		local dossier = champ:FindFirstChild("Oeufs")
		for _, modele in dossier and dossier:GetChildren() or {} do
			if modele:GetAttribute("Proprietaire") == joueur.UserId then
				modele:Destroy()
			end
		end
	end
	enCours[joueur] = nil
end)

---------------------------------------------------------------- comptes à rebours

while true do
	local maintenant = os.time()
	for _, champ in champs:GetChildren() do
		local dossier = champ:FindFirstChild("Oeufs")
		for _, modele in dossier and dossier:GetChildren() or {} do
			local reste = modele:GetAttribute("Fin") - maintenant
			local temps = modele.Minuteur.Temps
			local bouton = modele.PrimaryPart.Eclore
			local skip = modele.PrimaryPart:FindFirstChild("Passer")
			if reste > 0 then
				temps.Text = texteTemps(reste)
				if skip then skip.ActionText = "Skip (R$" .. Skip.palier(reste).prix .. ")" end
			elseif temps.Text ~= "Ready!" then
				temps.Text = "Ready!"
				temps.TextColor3 = Color3.fromRGB(130, 255, 150)
				bouton.Enabled = true
				if skip then skip:Destroy() end
			end
		end
	end
	task.wait(1)
end
