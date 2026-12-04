-- PetsEquipesUI (côté joueur) : un bouton "Pets" à droite de l'écran ouvre la liste des pets équipés,
-- avec pour chacun : son modèle 3D à côté, son nom (couleur de sa rareté), son poids et son passif.
-- Les pets sont des objets dans le sac (attributs Genre = "pets", Nom, Poids, Taille, Equipe) : on les lit ici.
-- Téléphone : le bouton va en haut à droite (le bas-droit est pris par l'argent et l'inventaire).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local joueur = Players.LocalPlayer
local S = require(ReplicatedStorage:WaitForChild("StyleUI"))
local DonneesPets = require(ReplicatedStorage:WaitForChild("DonneesPets"))
local DonneesBonbons = require(ReplicatedStorage:WaitForChild("DonneesBonbons"))
local modelesPets = ReplicatedStorage:WaitForChild("Modeles"):WaitForChild("Pets")
local gererPet = ReplicatedStorage:WaitForChild("GererPet") -- ("unequip", id) : le serveur vérifie tout

local TELEPHONE = UserInputService.PreferredInput == Enum.PreferredInput.Touch
local HAUTEUR_LIGNE = 120

local gui = Instance.new("ScreenGui")
gui.Name = "PetsEquipes"
gui.ResetOnSpawn = false
gui.Parent = joueur:WaitForChild("PlayerGui")

---------------------------------------------------------------- le bouton
local support, face = S.bouton(gui, "", S.VIOLET, 22, 16)
support.Name = "BoutonPets"
support.Size = UDim2.fromOffset(128, 58)
support.AnchorPoint = TELEPHONE and Vector2.new(1, 0) or Vector2.new(1, 0.5)
support.Position = TELEPHONE and UDim2.new(1, -12, 0, 8) or UDim2.new(1, -12, 0.5, 0)
local icone = Instance.new("Frame")
icone.BackgroundTransparency = 1
icone.Position = UDim2.fromOffset(4, 2)
icone.Size = UDim2.fromOffset(48, 48)
icone.ZIndex = 3
icone.Parent = face
S.icone3D(icone, modelesPets["Gummy Bear Cub"])
face.Texte.Text = "Pets"
face.Texte.Position = UDim2.fromOffset(52, 0)
face.Texte.Size = UDim2.new(1, -58, 1, 0)
face.Texte.TextXAlignment = Enum.TextXAlignment.Left

---------------------------------------------------------------- la fenêtre
local cadre, contenu, fermer = S.fenetre(gui, "EQUIPPED PETS", S.VIOLET, 520, 50 + DonneesPets.MAX_EQUIPES * (HAUTEUR_LIGNE + 10))
cadre.Visible = false
local liste = Instance.new("UIListLayout")
liste.Padding = UDim.new(0, 10)
liste.SortOrder = Enum.SortOrder.LayoutOrder
liste.Parent = contenu

local function couleurRarete(rarete)
	local r = DonneesBonbons.rarete(rarete)
	return r and r.couleur or S.GRIS
end

-- texte sur une ligne, aligné à gauche
local function ligne(parent, contenu, taille, couleur, police, y, hauteur)
	local t = S.texte(parent, contenu, taille, couleur, police)
	t.Position = UDim2.fromOffset(0, y)
	t.Size = UDim2.new(1, 0, 0, hauteur)
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Top
	t.TextWrapped = true
	t.RichText = true
	return t
end

-- Les pets équipés (dans le sac ou en main)
local function petsEquipes()
	local liste = {}
	for _, conteneur in { joueur:FindFirstChild("Backpack"), joueur.Character } do
		for _, o in conteneur and conteneur:GetChildren() or {} do
			if o:IsA("Tool") and o:GetAttribute("Genre") == "pets" and o:GetAttribute("Equipe") then
				table.insert(liste, o)
			end
		end
	end
	return liste
end

local signature -- pour ne reconstruire que si les pets équipés ont changé
local function rafraichir()
	local pets = petsEquipes()
	local ids = {}
	for _, o in pets do table.insert(ids, tostring(o:GetAttribute("Id"))) end
	table.sort(ids)
	local nouvelle = table.concat(ids, ",")
	if nouvelle == signature then return end
	signature = nouvelle
	for _, c in contenu:GetChildren() do
		if c:IsA("GuiObject") then c:Destroy() end
	end

	for i = 1, DonneesPets.MAX_EQUIPES do
		local o = pets[i]
		local infos = o and DonneesPets.pet(o:GetAttribute("Nom"))
		local carte = S.carte(contenu, infos and couleurRarete(infos.rarete))
		carte.LayoutOrder = i
		carte.Size = UDim2.new(1, 0, 0, HAUTEUR_LIGNE)

		if not infos then -- place libre
			local vide = S.texte(carte, "Empty slot\n<font size=\"14\">Hold a pet and click to equip it.</font>", 22, S.GRIS)
			vide.RichText = true
			vide.Size = UDim2.fromScale(1, 1)
		else
			-- le modèle du pet, à gauche
			local fondModele = Instance.new("Frame")
			fondModele.Position = UDim2.fromOffset(8, 8)
			fondModele.Size = UDim2.fromOffset(HAUTEUR_LIGNE - 16, HAUTEUR_LIGNE - 16)
			fondModele.BackgroundColor3 = couleurRarete(infos.rarete):Lerp(S.BLANC, 0.75)
			fondModele.Parent = carte
			S.coin(fondModele, 12)
			local modele = modelesPets:FindFirstChild(infos.nom)
			if modele then S.icone3D(fondModele, modele, Vector3.new(0.35, 0.2, -1)) end

			-- les infos, à droite
			local zone = Instance.new("Frame")
			zone.BackgroundTransparency = 1
			zone.Position = UDim2.fromOffset(HAUTEUR_LIGNE + 4, 8)
			zone.Size = UDim2.new(1, -HAUTEUR_LIGNE - 14, 1, -16)
			zone.Parent = carte
			local nom = ligne(zone, infos.nom, 24, couleurRarete(infos.rarete), S.POLICE, 0, 28)
			local contourNom = Instance.new("UIStroke")
			contourNom.Color = S.CHOCO
			contourNom.Thickness = 1.5
			contourNom.Parent = nom
			local pastille = S.pastille(zone, infos.rarete, couleurRarete(infos.rarete))
			pastille.AnchorPoint = Vector2.new(1, 0)
			pastille.Position = UDim2.new(1, 0, 0, 2)

			-- croix rouge en haut à droite du modèle (loin de la croix qui ferme la fenêtre) : déséquiper ce pet
			local supportX, croix = S.bouton(fondModele, "X", S.ROUGE, 18, 16)
			supportX.Name = "Desequiper"
			supportX.AnchorPoint = Vector2.new(0.5, 0.5)
			supportX.Position = UDim2.new(1, -4, 0, 4)
			supportX.Size = UDim2.fromOffset(30, 34)
			supportX.ZIndex = 5
			croix.Activated:Connect(function()
				gererPet:FireServer("unequip", o:GetAttribute("Id"))
			end)
			ligne(zone, string.format("%.2f kg", o:GetAttribute("Poids") or 0), 16, S.CHOCO, S.POLICE, 30, 20)
			ligne(zone, string.format("<b>%s</b> <font color=\"#a56eff\">(power x%.2f)</font>\n%s",
				infos.passif, DonneesPets.force(o:GetAttribute("Taille")), infos.effet), 14, S.CHOCO, S.POLICE_TEXTE, 52, 52)
		end
	end
end

---------------------------------------------------------------- ouvrir / fermer
local function montrer(visible)
	cadre.Visible = visible
	if visible then
		signature = nil -- toujours à jour à l'ouverture
		rafraichir()
		S.apparaitre(cadre)
	end
end
face.Activated:Connect(function() montrer(not cadre.Visible) end)
fermer.Activated:Connect(function() montrer(false) end)

-- équiper / ranger un pet pendant que la fenêtre est ouverte : la liste suit
task.spawn(function()
	while true do
		if cadre.Visible then rafraichir() end
		task.wait(0.5)
	end
end)
