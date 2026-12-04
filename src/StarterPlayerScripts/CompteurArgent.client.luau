-- CompteurArgent (côté joueur) : l'argent du joueur, toujours visible en bas à gauche
-- (sur téléphone : à droite, au-dessus du bouton de saut, sous le bouton Inventory d'InventaireUI).
-- Il lit leaderstats.Cash (déjà mis en forme par le serveur, ex. "1.2M") : rien n'est décidé ici.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local S = require(ReplicatedStorage:WaitForChild("StyleUI"))

local joueur = Players.LocalPlayer
local cash = joueur:WaitForChild("leaderstats"):WaitForChild("Cash")

local gui = Instance.new("ScreenGui")
gui.Name = "CompteurArgent"
gui.ResetOnSpawn = false
gui.Parent = joueur:WaitForChild("PlayerGui")

local carte = S.carte(gui, S.fonce(S.MENTHE, 0.15))
local mobile = UserInputService.PreferredInput == Enum.PreferredInput.Touch -- tactile (vrai téléphone ou émulateur de Studio)
if mobile then
	carte.AnchorPoint = Vector2.new(1, 1)
	carte.Position = UDim2.new(1, -14, 1, -180) -- le coin bas-droit est au bouton de saut
else
	carte.AnchorPoint = Vector2.new(0, 1)
	carte.Position = UDim2.new(0, 14, 1, -14)
end
carte.Size = UDim2.fromOffset(0, 52)
carte.AutomaticSize = Enum.AutomaticSize.X
local echelle = Instance.new("UIScale")
echelle.Parent = carte

local marge = Instance.new("UIPadding")
marge.PaddingLeft = UDim.new(0, 6)
marge.PaddingRight = UDim.new(0, 14)
marge.Parent = carte
local ligne = Instance.new("UIListLayout")
ligne.FillDirection = Enum.FillDirection.Horizontal
ligne.VerticalAlignment = Enum.VerticalAlignment.Center
ligne.Padding = UDim.new(0, 6)
ligne.Parent = carte

-- icône : pièce verte avec un "$", en relief (dégradé + reflet + contour chocolat)
local piece = Instance.new("Frame")
piece.Size = UDim2.fromOffset(40, 40)
piece.BackgroundColor3 = S.MENTHE
piece.Parent = carte
S.coin(piece, 20)
S.contour(piece, 2.5, S.CHOCO)
local relief = Instance.new("UIGradient")
relief.Rotation = 90
relief.Color = ColorSequence.new(Color3.fromRGB(150, 245, 180), S.VERT_PRIX)
relief.Parent = piece
S.reflet(piece, 16)
local dollar = S.texteContour(piece, "$", 30, 2)
dollar.Size = UDim2.fromScale(1, 1)
dollar.Position = UDim2.fromOffset(0, 1)
dollar.ZIndex = 3

local valeur = S.texte(carte, cash.Value, 28, S.VERT_PRIX)
valeur.AutomaticSize = Enum.AutomaticSize.X
valeur.Size = UDim2.fromOffset(0, 44)
valeur.LayoutOrder = 1

-- petit rebond à chaque changement, pour voir l'argent bouger
cash.Changed:Connect(function()
	valeur.Text = cash.Value
	echelle.Scale = 1.12
	S.anim(echelle, { Scale = 1 }, 0.3, Enum.EasingStyle.Back)
end)
