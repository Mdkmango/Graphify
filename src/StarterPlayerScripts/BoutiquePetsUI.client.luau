-- BoutiquePetsUI (côté joueur)
-- 1) La fenêtre du Pet Shop (s'ouvre sur le cercle devant le comptoir) : les 3 œufs, leurs chances, le bouton Buy.
-- 2) L'animation d'ouverture : l'œuf tremble, éclate, et le pet apparaît avec son poids.
-- Le client ne fait que DEMANDER l'achat : le tirage se fait sur le serveur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local DonneesPets = require(ReplicatedStorage:WaitForChild("DonneesPets"))
local DonneesBonbons = require(ReplicatedStorage:WaitForChild("DonneesBonbons"))
local formater = require(ReplicatedStorage:WaitForChild("FormatNombre"))
local S = require(ReplicatedStorage:WaitForChild("StyleUI"))
local Stock = require(ReplicatedStorage:WaitForChild("Stock"))
local acheter = ReplicatedStorage:WaitForChild("AcheterOeuf")
local oeufOuvert = ReplicatedStorage:WaitForChild("OeufOuvert")
local modeles = ReplicatedStorage:WaitForChild("Modeles")

local cercle = workspace:WaitForChild("Boutiques"):WaitForChild("CerclePets")
local zoneCercle = require(ReplicatedStorage:WaitForChild("ZoneCercle"))

local POLICE = Enum.Font.FredokaOne

local function texte(parent, contenu, taille, couleur)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = POLICE
	t.Text = contenu
	t.TextSize = taille
	t.TextColor3 = couleur
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Parent = parent
	return t
end

local function couleurRarete(rarete)
	return DonneesBonbons.rarete(rarete).couleur
end

-- Petit aperçu 3D d'un modèle dans un cadre. Renvoie la copie du modèle (pour la faire tourner)
local function apercu3D(cadre, modele, angle)
	local copie = modele:Clone()
	copie:PivotTo(CFrame.Angles(0, math.rad(angle or 25), 0))
	copie.Parent = cadre
	local centre, taille = copie:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local distance = taille.Magnitude / 2 / math.tan(math.rad(15)) * 0.95
	camera.CFrame = CFrame.lookAt(centre.Position + Vector3.new(0, taille.Y * 0.15, -distance), centre.Position)
	camera.Parent = cadre
	cadre.CurrentCamera = camera
	return copie
end

-- Un seul achat à la fois : on ignore les clics pendant qu'un achat ou une ouverture est en cours
local occupe = false
local ouvertureEnCours = false

---------------------------------------------------------------- la fenêtre de la boutique

local gui = Instance.new("ScreenGui")
gui.Name = "BoutiquePets"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local fenetre, contenu, fermer = S.fenetre(gui, "PET SHOP", S.ROSE, 580, 54 + 34 + #DonneesPets.Oeufs * 162)

local liste = Instance.new("Frame")
liste.Size = UDim2.fromScale(1, 1)
liste.BackgroundTransparency = 1
liste.Parent = contenu
local rangement = Instance.new("UIListLayout")
rangement.Padding = UDim.new(0, 12)
rangement.SortOrder = Enum.SortOrder.LayoutOrder
rangement.Parent = liste
local marge = Instance.new("UIPadding") -- de la place pour les contours épais
marge.PaddingTop = UDim.new(0, 6)
marge.Parent = liste
-- en haut : temps avant le prochain stock
local minuteur = S.texte(liste, "", 20, S.fonce(S.CREME_FONCE, 0.55))
minuteur.LayoutOrder = 0
minuteur.Size = UDim2.new(1, 0, 0, 24)
local majBoutons = {} -- une fonction par carte

for i, oeuf in DonneesPets.Oeufs do
	local carte = S.carte(liste, oeuf.couleur:Lerp(S.BLANC, 0.2))
	carte.LayoutOrder = i
	carte.Size = UDim2.new(1, 0, 0, 150)

	-- l'œuf en 3D sur un fond de sa couleur
	local fondOeuf = Instance.new("Frame")
	fondOeuf.Position = UDim2.fromOffset(10, 10)
	fondOeuf.Size = UDim2.fromOffset(96, 130)
	fondOeuf.BackgroundColor3 = oeuf.couleur:Lerp(S.BLANC, 0.55)
	fondOeuf.Parent = carte
	S.coin(fondOeuf, 14)
	S.contour(fondOeuf, 3, oeuf.couleur:Lerp(S.BLANC, 0.1))
	S.reflet(fondOeuf, 10)
	local vue = Instance.new("ViewportFrame")
	vue.Size = UDim2.fromScale(1, 1)
	vue.BackgroundTransparency = 1
	vue.Ambient = Color3.fromRGB(205, 205, 205)
	vue.LightDirection = Vector3.new(-1, -1.5, -1)
	vue.ZIndex = 3
	vue.Parent = fondOeuf
	apercu3D(vue, modeles.Oeufs[oeuf.nom], 0)

	local nom = S.texte(carte, oeuf.nom, 25)
	nom.Position = UDim2.fromOffset(118, 8)
	nom.Size = UDim2.new(1, -250, 0, 30)
	nom.TextXAlignment = Enum.TextXAlignment.Left

	-- chances de chaque pet, du plus courant au plus rare, couleur de sa rareté
	local noms = {}
	for nomPet in oeuf.chances do table.insert(noms, nomPet) end
	table.sort(noms, function(a, b) return oeuf.chances[a] > oeuf.chances[b] end)
	local grille = Instance.new("Frame")
	grille.Position = UDim2.fromOffset(118, 40)
	grille.Size = UDim2.new(1, -250, 0, 102)
	grille.BackgroundTransparency = 1
	grille.Parent = carte
	local disposition = Instance.new("UIGridLayout")
	disposition.CellSize = UDim2.new(0.5, -4, 0, 18)
	disposition.CellPadding = UDim2.fromOffset(4, 3)
	disposition.SortOrder = Enum.SortOrder.LayoutOrder
	disposition.Parent = grille
	for k, nomPet in noms do
		local pet = DonneesPets.pet(nomPet)
		local ligne = S.texte(grille, string.format("%s  <b>%s%%</b>", nomPet, tostring(oeuf.chances[nomPet])), 13, couleurRarete(pet.rarete):Lerp(Color3.new(0, 0, 0), 0.3), S.POLICE_TEXTE)
		ligne.RichText = true
		ligne.LayoutOrder = k
		ligne.TextXAlignment = Enum.TextXAlignment.Left
		ligne.TextScaled = true
		local maxi = Instance.new("UITextSizeConstraint")
		maxi.MaxTextSize = 13
		maxi.Parent = ligne
	end

	local support, achat = S.bouton(carte, "$" .. formater(oeuf.prix), S.MENTHE, 24)
	support.Name = "Acheter"
	support.AnchorPoint = Vector2.new(1, 0.5)
	support.Position = UDim2.new(1, -12, 0.5, 0)
	support.Size = UDim2.fromOffset(112, 62)
	table.insert(majBoutons, function()
		local etat = Stock.etat(Players.LocalPlayer, oeuf.nom)
		S.colorer(support, etat == "dispo" and S.MENTHE or S.GRIS)
		achat.Texte.Text = etat == "dispo" and "$" .. formater(oeuf.prix) or etat == "achete" and "Bought" or "Sold out"
	end)
	achat.Activated:Connect(function()
		if occupe or Stock.etat(Players.LocalPlayer, oeuf.nom) ~= "dispo" then return end
		occupe = true
		acheter:FireServer(oeuf.nom)
		-- si le serveur refuse (pas assez de Cash…), on débloque après un court instant
		task.delay(1.5, function()
			if not ouvertureEnCours then occupe = false end
		end)
	end)
end

-- les boutons suivent le stock ; le minuteur tourne quand la fenêtre est ouverte
local function majTout()
	for _, maj in majBoutons do maj() end
end
Stock.surChangement(Players.LocalPlayer, majTout)
majTout()
task.spawn(function()
	while true do
		if gui.Enabled then minuteur.Text = "🕒 New stock in " .. Stock.minuteur() end
		task.wait(1)
	end
end)

zoneCercle(cercle, function(dessus) -- pas par-dessus l'ouverture d'un œuf
	gui.Enabled = dessus and not ouvertureEnCours
	if gui.Enabled then S.apparaitre(fenetre) end
end)
fermer.Activated:Connect(function() gui.Enabled = false end)

---------------------------------------------------------------- l'ouverture de l'œuf

local ecran = Instance.new("ScreenGui")
ecran.Name = "OuvertureOeuf"
ecran.ResetOnSpawn = false
ecran.DisplayOrder = 10
ecran.IgnoreGuiInset = true
ecran.Enabled = false
ecran.Parent = Players.LocalPlayer.PlayerGui

local fond = Instance.new("TextButton") -- bouton plein écran : un clic ferme quand c'est fini
fond.AutoButtonColor = false
fond.Text = ""
fond.Size = UDim2.fromScale(1, 1)
fond.BackgroundColor3 = Color3.fromRGB(20, 10, 30)
fond.BackgroundTransparency = 0.15
fond.Parent = ecran

local scene = Instance.new("ViewportFrame")
scene.AnchorPoint = Vector2.new(0.5, 0.5)
scene.Position = UDim2.fromScale(0.5, 0.42)
scene.Size = UDim2.fromOffset(320, 320)
scene.BackgroundTransparency = 1
scene.Ambient = Color3.fromRGB(210, 210, 210)
scene.LightDirection = Vector3.new(-1, -1, -1)
scene.Parent = fond

local eclair = Instance.new("Frame")
eclair.Size = UDim2.fromScale(1, 1)
eclair.BackgroundColor3 = Color3.new(1, 1, 1)
eclair.BackgroundTransparency = 1
eclair.Parent = fond

local nomPetTexte = texte(fond, "", 40, Color3.new(1, 1, 1))
nomPetTexte.AnchorPoint = Vector2.new(0.5, 0)
nomPetTexte.Position = UDim2.new(0.5, 0, 0.42, 165)
nomPetTexte.Size = UDim2.new(1, 0, 0, 46)
nomPetTexte.TextXAlignment = Enum.TextXAlignment.Center
local contourNom = Instance.new("UIStroke")
contourNom.Thickness = 3
contourNom.Color = Color3.fromRGB(30, 15, 40)
contourNom.Parent = nomPetTexte

local infoTexte = texte(fond, "", 22, Color3.fromRGB(255, 240, 220))
infoTexte.AnchorPoint = Vector2.new(0.5, 0)
infoTexte.Position = UDim2.new(0.5, 0, 0.42, 212)
infoTexte.Size = UDim2.new(1, 0, 0, 28)
infoTexte.TextXAlignment = Enum.TextXAlignment.Center
infoTexte.RichText = true

local consigne = texte(fond, "Click to continue", 16, Color3.fromRGB(200, 190, 210))
consigne.AnchorPoint = Vector2.new(0.5, 1)
consigne.Position = UDim2.new(0.5, 0, 1, -30)
consigne.Size = UDim2.new(1, 0, 0, 20)
consigne.TextXAlignment = Enum.TextXAlignment.Center

local arcEnCiel = Instance.new("UIGradient") -- pour les pets Radiant
arcEnCiel.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 120, 150)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 230, 120)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(130, 230, 150)), ColorSequenceKeypoint.new(0.75, Color3.fromRGB(120, 190, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 140, 255)),
})

local fini = false
local rotation -- connexion qui fait tourner le pet

local function vider()
	if rotation then rotation:Disconnect() rotation = nil end
	for _, enfant in scene:GetChildren() do enfant:Destroy() end
end

fond.Activated:Connect(function()
	if fini then
		ecran.Enabled = false
		vider()
		ouvertureEnCours = false
		occupe = false
	end
end)

oeufOuvert.OnClientEvent:Connect(function(nomOeuf, nomPet, taille, poids)
	ouvertureEnCours = true
	occupe = true
	vider()
	fini = false
	gui.Enabled = false
	nomPetTexte.Text = ""
	infoTexte.Text = ""
	consigne.Visible = false
	arcEnCiel.Parent = nil
	ecran.Enabled = true

	-- 1) l'œuf tremble de plus en plus fort
	local oeuf = apercu3D(scene, modeles.Oeufs[nomOeuf], 0)
	local base = oeuf:GetPivot()
	for k = 1, 14 do
		local force = math.rad(4 + k * 1.6)
		oeuf:PivotTo(base * CFrame.Angles(0, 0, (k % 2 == 0) and force or -force))
		task.wait(0.09)
	end

	-- 2) éclair blanc, l'œuf disparaît
	eclair.BackgroundTransparency = 0
	vider()
	TweenService:Create(eclair, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()

	-- 3) le pet apparaît et tourne sur lui-même
	local pet = apercu3D(scene, modeles.Pets[nomPet], 0)
	local depart = pet:GetPivot()
	local angle = math.rad(180)
	rotation = RunService.RenderStepped:Connect(function(dt)
		angle += dt * 1.2
		pet:PivotTo(depart * CFrame.Angles(0, angle, 0))
	end)

	local infos = DonneesPets.pet(nomPet)
	local rarete = infos.rarete
	nomPetTexte.Text = nomPet
	nomPetTexte.TextColor3 = rarete == "Radiant" and Color3.new(1, 1, 1) or couleurRarete(rarete):Lerp(Color3.new(1, 1, 1), 0.25)
	if rarete == "Radiant" then arcEnCiel.Parent = nomPetTexte end
	local mot = taille >= 1.8 and "  <b>HUGE!</b>" or (taille >= 1.3 and "  <b>Big!</b>" or "")
	infoTexte.Text = string.format("%s  •  %.2f kg%s", rarete, poids, mot)
	task.wait(0.8)
	fini = true
	consigne.Visible = true
end)
