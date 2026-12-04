-- MenuVente (côté joueur) : quand le joueur marche sur le cercle devant le stand SELL, un menu s'ouvre.
--  - en haut : "Sell all candies" puis "Sell all pets" (les pets équipés sont gardés)
--  - dessous : la liste de ses bonbons et pets (icône 3D, nom, prix, bouton Sell)
--  - vendre des pets demande une confirmation (un pet vendu ne revient pas) ; les bonbons, non
-- Le menu se ferme quand on sort du cercle (ou avec X). C'est le serveur (Script Vente) qui vérifie et paie.
-- Le look vient du module StyleUI (le même pour toutes les fenêtres du jeu).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local joueur = Players.LocalPlayer
local vendre = ReplicatedStorage:WaitForChild("Vendre")
local DonneesPets = require(ReplicatedStorage:WaitForChild("DonneesPets"))
local formater = require(ReplicatedStorage:WaitForChild("FormatNombre"))
local S = require(ReplicatedStorage:WaitForChild("StyleUI"))
local cercle = workspace:WaitForChild("Boutiques"):WaitForChild("CercleVente")
local zoneCercle = require(ReplicatedStorage:WaitForChild("ZoneCercle"))

---------------------------------------------------------------- l'écran

local gui = Instance.new("ScreenGui")
gui.Name = "MenuVente"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = joueur:WaitForChild("PlayerGui")

local fenetre, contenu, fermer = S.fenetre(gui, "SELL", S.MENTHE, 460, 520)
fenetre.ZIndex = 1

local supportBonbons, tousBonbons = S.bouton(contenu, "", S.MENTHE, 24)
supportBonbons.Name = "TousBonbons"
supportBonbons.Size = UDim2.new(1, 0, 0, 56)
local supportPets, tousPets = S.bouton(contenu, "", S.ROSE, 24)
supportPets.Name = "TousPets"
supportPets.Position = UDim2.fromOffset(0, 64)
supportPets.Size = UDim2.new(1, 0, 0, 56)

-- zone creusée où défile la liste
local creux = Instance.new("Frame")
creux.Name = "Creux"
creux.Position = UDim2.fromOffset(0, 132)
creux.Size = UDim2.new(1, 0, 1, -132)
creux.BackgroundColor3 = S.CREME_FONCE
creux.Parent = contenu
S.coin(creux, 16)

local liste = Instance.new("ScrollingFrame")
liste.Name = "Liste"
liste.Position = UDim2.fromOffset(8, 8)
liste.Size = UDim2.new(1, -12, 1, -16)
liste.BackgroundTransparency = 1
liste.BorderSizePixel = 0
liste.ScrollBarThickness = 6
liste.ScrollBarImageColor3 = S.CHOCO
liste.AutomaticCanvasSize = Enum.AutomaticSize.Y
liste.CanvasSize = UDim2.new()
liste.Parent = creux
local rang = Instance.new("UIListLayout")
rang.Padding = UDim.new(0, 8)
rang.SortOrder = Enum.SortOrder.LayoutOrder
rang.Parent = liste
local margeListe = Instance.new("UIPadding") -- de la place pour les contours épais
margeListe.PaddingTop = UDim.new(0, 3)
margeListe.PaddingLeft = UDim.new(0, 3)
margeListe.PaddingRight = UDim.new(0, 6)
margeListe.Parent = liste

local vide = S.texte(creux, "Harvest candies or hatch pets, then come back to sell them!", 18, S.fonce(S.CREME_FONCE, 0.45))
vide.Position = UDim2.fromOffset(20, 0)
vide.Size = UDim2.new(1, -40, 1, 0)
vide.TextWrapped = true

-- confirmation (pets) : la fenêtre "SURE?" commune (StyleUI)
local demander, fermerConfirmation = S.confirmation(gui, "Sell")

---------------------------------------------------------------- remplir

-- bonbons et pets que le joueur possède (les objets de sa barre, créés par le serveur)
local function possedes()
	local bonbons, pets = {}, {}
	for _, conteneur in { joueur:FindFirstChild("Backpack"), joueur.Character } do
		for _, o in conteneur and conteneur:GetChildren() or {} do
			if o:IsA("Tool") then
				local genre = o:GetAttribute("Genre")
				if genre == "bonbons" then table.insert(bonbons, o) end
				if genre == "pets" then table.insert(pets, o) end
			end
		end
	end
	return bonbons, pets
end

local function prixPet(o) return DonneesPets.prixVente(o:GetAttribute("Nom"), o:GetAttribute("Taille")) end

-- une ligne : icône 3D | nom + détail | prix | bouton Sell
local function ligne(o, ordre, prix, couleur, detail, quandVendre)
	local carte = S.carte(liste, couleur)
	carte.LayoutOrder = ordre
	carte.Size = UDim2.new(1, 0, 0, 64)

	local fondIcone = Instance.new("Frame")
	fondIcone.Position = UDim2.fromOffset(7, 7)
	fondIcone.Size = UDim2.fromOffset(50, 50)
	fondIcone.BackgroundColor3 = couleur:Lerp(S.BLANC, 0.75)
	fondIcone.Parent = carte
	S.coin(fondIcone, 12)
	S.icone3D(fondIcone, o)

	local nom = S.texte(carte, o.Name, 19)
	nom.Position = UDim2.fromOffset(66, 9)
	nom.Size = UDim2.new(1, -230, 0, 24)
	nom.TextXAlignment = Enum.TextXAlignment.Left
	nom.TextTruncate = Enum.TextTruncate.AtEnd
	local sous = S.texte(carte, detail, 14, S.fonce(S.CREME_FONCE, 0.5), S.POLICE_TEXTE)
	sous.Position = UDim2.fromOffset(66, 34)
	sous.Size = UDim2.new(1, -230, 0, 18)
	sous.TextXAlignment = Enum.TextXAlignment.Left
	sous.TextTruncate = Enum.TextTruncate.AtEnd

	local valeur = S.texte(carte, "$" .. formater(prix), 21, S.VERT_PRIX)
	valeur.AnchorPoint = Vector2.new(1, 0)
	valeur.Position = UDim2.new(1, -94, 0, 0)
	valeur.Size = UDim2.new(0, 70, 1, 0)
	valeur.TextXAlignment = Enum.TextXAlignment.Right

	local support, b = S.bouton(carte, "Sell", couleur, 19, 10)
	support.Name = "Vendre"
	support.AnchorPoint = Vector2.new(1, 0.5)
	support.Position = UDim2.new(1, -10, 0.5, 0)
	support.Size = UDim2.fromOffset(74, 44)
	b.Activated:Connect(quandVendre)
end

local libres, totalPets = 0, 0 -- pets non équipés (ceux que "Sell all pets" vend)

local function remplir()
	for _, c in liste:GetChildren() do
		if c:IsA("Frame") then c:Destroy() end
	end
	local bonbons, pets = possedes()
	-- les plus précieux en premier
	table.sort(bonbons, function(a, b) return (a:GetAttribute("Valeur") or 0) > (b:GetAttribute("Valeur") or 0) end)
	table.sort(pets, function(a, b) return prixPet(a) > prixPet(b) end)

	libres, totalPets = 0, 0
	for _, p in pets do
		if not p:GetAttribute("Equipe") then
			libres += 1
			totalPets += prixPet(p)
		end
	end
	tousBonbons.Texte.Text = "Sell all candies (" .. #bonbons .. ")"
	tousPets.Texte.Text = "Sell all pets (" .. libres .. ")"
	S.colorer(supportBonbons, #bonbons == 0 and S.GRIS or S.MENTHE)
	S.colorer(supportPets, libres == 0 and S.GRIS or S.ROSE)

	for i, o in bonbons do
		local mutations = o:GetAttribute("Mutations")
		ligne(o, i, o:GetAttribute("Valeur") or 0, S.MENTHE, mutations ~= nil and mutations ~= "" and ("✨ " .. mutations) or "Candy", function()
			vendre:FireServer("candy", o:GetAttribute("Id"))
		end)
	end
	for i, o in pets do
		local infos = DonneesPets.pet(o:GetAttribute("Nom"))
		local detail = (infos and infos.rarete or "Pet") .. (o:GetAttribute("Equipe") and "  •  Equipped" or "")
		ligne(o, #bonbons + i, prixPet(o), S.ROSE, detail, function()
			demander("Sell <b>" .. o.Name .. "</b> for <b>$" .. formater(prixPet(o)) .. "</b>?", function()
				vendre:FireServer("pet", o:GetAttribute("Id"))
			end)
		end)
	end
	vide.Visible = #bonbons + #pets == 0
end

tousBonbons.Activated:Connect(function()
	vendre:FireServer("allCandies")
end)
tousPets.Activated:Connect(function()
	if libres == 0 then
		vendre:FireServer("allPets") -- le serveur répond "No pets to sell"
		return
	end
	demander("Sell <b>" .. libres .. " " .. (libres > 1 and "pets" or "pet") .. "</b> for <b>$" .. formater(totalPets) .. "</b>?\nEquipped pets are kept.", function()
		vendre:FireServer("allPets")
	end)
end)

-- plusieurs changements d'un coup (vendre tous les bonbons…) = 1 seul rafraîchissement
local aRafraichir = false
local function demanderRafraichir()
	if aRafraichir or not gui.Enabled then return end
	aRafraichir = true
	task.defer(function()
		aRafraichir = false
		if gui.Enabled then remplir() end
	end)
end

local function surveiller(conteneur)
	conteneur.ChildAdded:Connect(demanderRafraichir)
	conteneur.ChildRemoved:Connect(demanderRafraichir)
end
surveiller(joueur:WaitForChild("Backpack"))
if joueur.Character then surveiller(joueur.Character) end
joueur.CharacterAdded:Connect(function(perso)
	surveiller(perso)
	surveiller(joueur:WaitForChild("Backpack")) -- le sac est recréé à chaque réapparition
end)

---------------------------------------------------------------- ouvrir / fermer avec le cercle

local function ouvrir(visible)
	if gui.Enabled == visible then return end
	fermerConfirmation()
	gui.Enabled = visible
	if visible then
		remplir()
		S.apparaitre(fenetre)
	end
end

-- fermé avec X : il se rouvrira seulement quand on reviendra sur le cercle
fermer.Activated:Connect(function() ouvrir(false) end)
zoneCercle(cercle, ouvrir)
