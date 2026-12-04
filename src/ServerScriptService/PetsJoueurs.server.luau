-- PetsJoueurs (SERVEUR)
-- 1) Reçoit les demandes du joueur (clic avec le pet en main) : équiper / ranger un pet (tout est vérifié ici).
--    Pas de suppression : les pets pourront être vendus plus tard (décision de l'utilisateur).
-- 2) Fait apparaître les pets équipés dans le monde (dossier workspace.PetsSuivants).
--    Leur déplacement derrière le joueur est fait par chaque client (LocalScript SuiviPets) : c'est plus fluide.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economie = require(script.Parent.Economie)
local messageJoueur = ReplicatedStorage:WaitForChild("MessageJoueur")
local modelesPets = ReplicatedStorage.Modeles.Pets

local gerer = Instance.new("RemoteEvent")
gerer.Name = "GererPet" -- (action "equip" / "unequip", id du pet)
gerer.Parent = ReplicatedStorage

local dossier = Instance.new("Folder")
dossier.Name = "PetsSuivants"
dossier.Parent = workspace

local attente = {} -- petit verrou anti double-clic par joueur

gerer.OnServerEvent:Connect(function(joueur, action, id)
	if typeof(action) ~= "string" or typeof(id) ~= "string" or attente[joueur] then return end
	attente[joueur] = true
	task.delay(0.25, function() attente[joueur] = nil end)

	if action == "equip" or action == "unequip" then
		local ok, message = Economie.equiperPet(joueur, id, action == "equip")
		if not ok and message then
			messageJoueur:FireClient(joueur, '<font color="#ff7070">' .. message .. "</font>")
		elseif ok then
			messageJoueur:FireClient(joueur, action == "equip" and "Pet equipped! It follows you now." or "Pet put away.")
		end
	end
end)

-- Refait les modèles des pets équipés d'un joueur
local function mettreAJour(joueur)
	local d = Economie.donnees(joueur)
	local voulus = {}
	for _, pet in d and d.pets or {} do
		if pet.equipe then voulus[pet.id] = pet end
	end
	-- enlever ceux qui ne sont plus équipés
	for _, modele in dossier:GetChildren() do
		if modele:GetAttribute("Proprietaire") == joueur.UserId then
			if voulus[modele:GetAttribute("Id")] then
				voulus[modele:GetAttribute("Id")] = nil -- déjà là
			else
				modele:Destroy()
			end
		end
	end
	-- ajouter les nouveaux
	local racine = joueur.Character and joueur.Character:FindFirstChild("HumanoidRootPart")
	for id, pet in voulus do
		local source = modelesPets:FindFirstChild(pet.nom)
		if source then
			local modele = source:Clone()
			modele.Name = pet.nom
			modele:ScaleTo(modele:GetScale() * pet.taille)
			for _, p in modele:GetDescendants() do
				if p:IsA("BasePart") then
					p.Anchored = true
					p.CanCollide = false
					p.CanQuery = false
					p.CanTouch = false
				end
			end
			modele:SetAttribute("Proprietaire", joueur.UserId)
			modele:SetAttribute("Id", id)
			if racine then modele:PivotTo(racine.CFrame * CFrame.new(0, -2, 4)) end
			modele.Parent = dossier
		end
	end
	-- place de chaque pet autour du joueur (1, 2…), dans un ordre fixe
	local siens = {}
	for _, modele in dossier:GetChildren() do
		if modele:GetAttribute("Proprietaire") == joueur.UserId then table.insert(siens, modele) end
	end
	table.sort(siens, function(a, b) return a:GetAttribute("Id") < b:GetAttribute("Id") end)
	for i, modele in siens do modele:SetAttribute("Place", i) end
end

Economie.quandPetsChangent(mettreAJour)

Players.PlayerRemoving:Connect(function(joueur)
	for _, modele in dossier:GetChildren() do
		if modele:GetAttribute("Proprietaire") == joueur.UserId then modele:Destroy() end
	end
	attente[joueur] = nil
end)
