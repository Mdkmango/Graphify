-- BarreHaut (côté joueur) : 3 boutons à gauche, centrés en hauteur, pour se téléporter.
-- Sell = stand de vente, Home = son champ, Tools = Tool Shop.
-- Choix d'interface (recherches sur les UI de jeux Roblox) :
--  - à gauche, centrés en hauteur : le haut de l'écran est pris par les notifications (demande de
--    l'utilisateur), les coins par Roblox et le bas-gauche par le joystick sur mobile
--  - style commun StyleUI : bouton en relief (lèvre qui s'enfonce), reflet, contour chocolat
--  - une vraie icône 3D (modèle du jeu) au lieu d'un emoji, + le mot
--  - grisé + petite barre qui se vide pendant l'attente (on voit quand on peut recliquer)
--  - les boutons glissent depuis la gauche à l'arrivée dans le jeu
-- Le serveur (Script Teleportation) décide où aller : ici on envoie juste le nom.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local joueur = Players.LocalPlayer
local teleporter = ReplicatedStorage:WaitForChild("Teleporter")
local S = require(ReplicatedStorage:WaitForChild("StyleUI"))
local modeles = ReplicatedStorage:WaitForChild("Modeles")

local ATTENTE = 2 -- même valeur que sur le serveur
local BOUTONS = {
	{ id = "Sell", couleur = S.MENTHE, icone = modeles.Bonbons["Golden Candy"] },
	{ id = "Home", couleur = S.ROSE, icone = modeles.Arbres["Bubblegum Blossom"] },
	{ id = "Tools", couleur = S.CARAMEL, icone = modeles.Outils["Syrup Can"] },
}

local gui = Instance.new("ScreenGui")
gui.Name = "BarreHaut"
gui.ResetOnSpawn = false
gui.Parent = joueur:WaitForChild("PlayerGui")

local barre = Instance.new("Frame")
barre.Name = "Barre"
barre.AnchorPoint = Vector2.new(0, 0.5)
-- centré à mi-hauteur ; sur téléphone un peu plus haut, loin de la barre d'objets et du joystick
local TELEPHONE = game:GetService("UserInputService").PreferredInput == Enum.PreferredInput.Touch
local PLACE = UDim2.new(0, 12, 0.5, TELEPHONE and -30 or 0)
barre.Position = UDim2.new(0, -160, 0.5, 0) -- part de hors de l'écran, puis glisse (voir en bas)
barre.Size = UDim2.fromOffset(128, 0)
barre.AutomaticSize = Enum.AutomaticSize.Y
barre.BackgroundTransparency = 1
barre.Parent = gui
local rang = Instance.new("UIListLayout")
rang.FillDirection = Enum.FillDirection.Vertical
rang.Padding = UDim.new(0, 10) -- des boutons qui ne se touchent pas = moins de clics ratés
rang.SortOrder = Enum.SortOrder.LayoutOrder
rang.Parent = barre

local son = Instance.new("Sound")
son.SoundId = "rbxasset://sounds/electronicpingshort.wav"
son.Volume = 0.4
son.Parent = gui

local enAttente = false
local boutons = {}

-- grisé pendant l'attente (avec une barre qui se vide), puis la couleur revient
local function griser(actif)
	for _, b in boutons do
		S.colorer(b.support, actif and S.GRIS or b.couleur)
		b.recharge.Visible = actif
		if actif then
			b.recharge.Size = UDim2.new(1, -24, 0, 5)
			TweenService:Create(b.recharge, TweenInfo.new(ATTENTE, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 5) }):Play()
		end
	end
end

for i, infos in BOUTONS do
	local support, face = S.bouton(barre, "", infos.couleur, 22, 16)
	support.Name = infos.id
	support.LayoutOrder = i
	support.Size = UDim2.fromOffset(128, 58) -- 53 px de face : bien au-dessus des ~44 px minimum pour un doigt

	local icone = Instance.new("Frame")
	icone.BackgroundTransparency = 1
	icone.Position = UDim2.fromOffset(4, 2)
	icone.Size = UDim2.fromOffset(48, 48)
	icone.ZIndex = 3
	icone.Parent = face
	S.icone3D(icone, infos.icone)

	local mot = face.Texte
	mot.Text = infos.id
	mot.Position = UDim2.fromOffset(52, 0)
	mot.Size = UDim2.new(1, -58, 1, 0)
	mot.TextXAlignment = Enum.TextXAlignment.Left

	local recharge = Instance.new("Frame") -- petite barre en bas qui se vide pendant l'attente
	recharge.Name = "Recharge"
	recharge.Position = UDim2.new(0, 12, 1, -9)
	recharge.BackgroundColor3 = S.BLANC
	recharge.BorderSizePixel = 0
	recharge.Visible = false
	recharge.ZIndex = 4
	recharge.Parent = face
	S.coin(recharge, 3)

	table.insert(boutons, { support = support, couleur = infos.couleur, recharge = recharge })

	face.Activated:Connect(function()
		if enAttente then return end
		enAttente = true
		son:Play()
		teleporter:FireServer(infos.id)
		griser(true)
		task.delay(ATTENTE, function()
			enAttente = false
			griser(false)
		end)
	end)
end

-- arrivée : les boutons glissent depuis la gauche avec un petit rebond
task.delay(0.5, function() S.anim(barre, { Position = PLACE }, 0.6, Enum.EasingStyle.Back) end)
