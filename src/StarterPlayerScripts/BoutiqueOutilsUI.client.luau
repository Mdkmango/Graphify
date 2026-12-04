-- BoutiqueOutilsUI (côté joueur)
-- Ouvre la fenêtre de la boutique d'outils quand on marche sur le cercle devant le comptoir.
-- Le bouton d'achat ne fait que DEMANDER l'achat : c'est le serveur qui décide.
-- Le look vient du module StyleUI (le même pour toutes les fenêtres du jeu).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Outils = require(ReplicatedStorage:WaitForChild("DonneesOutils"))
local formater = require(ReplicatedStorage:WaitForChild("FormatNombre"))
local S = require(ReplicatedStorage:WaitForChild("StyleUI"))
local Stock = require(ReplicatedStorage:WaitForChild("Stock"))
local acheter = ReplicatedStorage:WaitForChild("AcheterOutil")

local cercle = workspace:WaitForChild("Boutiques"):WaitForChild("CercleOutils")
local zoneCercle = require(ReplicatedStorage:WaitForChild("ZoneCercle"))

---------------------------------------------------------------- la fenêtre

local gui = Instance.new("ScreenGui")
gui.Name = "BoutiqueOutils"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local fenetre, contenu, fermer = S.fenetre(gui, "TOOL SHOP", S.CARAMEL, 520, 54 + 34 + #Outils * 96)

local liste = Instance.new("Frame")
liste.Size = UDim2.fromScale(1, 1)
liste.BackgroundTransparency = 1
liste.Parent = contenu
local rangement = Instance.new("UIListLayout")
rangement.Padding = UDim.new(0, 10)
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

for i, outil in Outils do
	local carte = S.carte(liste, outil.couleur:Lerp(S.BLANC, 0.3))
	carte.LayoutOrder = i
	carte.Size = UDim2.new(1, 0, 0, 86)

	-- icône 3D de l'outil sur un rond de sa couleur
	local rond = Instance.new("Frame")
	rond.Position = UDim2.fromOffset(10, 10)
	rond.Size = UDim2.fromOffset(66, 66)
	rond.BackgroundColor3 = outil.couleur:Lerp(S.BLANC, 0.6)
	rond.Parent = carte
	S.coin(rond, 33)
	S.contour(rond, 3, outil.couleur:Lerp(S.BLANC, 0.2))
	local modele = ReplicatedStorage.Modeles.Outils:FindFirstChild(outil.nom)
	if modele then S.icone3D(rond, modele) end

	local nom = S.texte(carte, outil.nom, 23)
	nom.Position = UDim2.fromOffset(88, 10)
	nom.Size = UDim2.new(1, -210, 0, 26)
	nom.TextXAlignment = Enum.TextXAlignment.Left

	local desc = S.texte(carte, outil.description, 14, S.fonce(S.CREME_FONCE, 0.55), S.POLICE_TEXTE)
	desc.Position = UDim2.fromOffset(88, 38)
	desc.Size = UDim2.new(1, -210, 0, 40)
	desc.TextWrapped = true
	desc.TextXAlignment = Enum.TextXAlignment.Left
	desc.TextYAlignment = Enum.TextYAlignment.Top

	local support, achat = S.bouton(carte, "$" .. formater(outil.prix), S.MENTHE, 22)
	support.Name = "Acheter"
	support.AnchorPoint = Vector2.new(1, 0.5)
	support.Position = UDim2.new(1, -12, 0.5, 0)
	support.Size = UDim2.fromOffset(104, 56)
	table.insert(majBoutons, function()
		local etat = Stock.etat(Players.LocalPlayer, outil.nom)
		S.colorer(support, etat == "dispo" and S.MENTHE or S.GRIS)
		achat.Texte.Text = etat == "dispo" and "$" .. formater(outil.prix) or etat == "achete" and "Bought" or "Sold out"
	end)
	achat.Activated:Connect(function()
		if Stock.etat(Players.LocalPlayer, outil.nom) ~= "dispo" then return end
		acheter:FireServer(outil.nom)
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

---------------------------------------------------------------- ouvrir / fermer

-- s'ouvre sur le cercle (en rebondissant), se ferme quand on en sort
zoneCercle(cercle, function(dessus)
	gui.Enabled = dessus
	if dessus then S.apparaitre(fenetre) end
end)
fermer.Activated:Connect(function()
	gui.Enabled = false
end)
