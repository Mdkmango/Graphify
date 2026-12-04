-- AnnoncesSachets (côté joueur)
-- Quand le serveur annonce un sachet très rare sur le tapis :
-- un message dans le chat + une petite bannière en haut de l'écran.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")

local Donnees = require(ReplicatedStorage:WaitForChild("DonneesBonbons"))
local S = require(ReplicatedStorage:WaitForChild("StyleUI"))
local annonce = ReplicatedStorage:WaitForChild("AnnonceSachet")
local messageJoueur = ReplicatedStorage:WaitForChild("MessageJoueur")

local DUREE_AFFICHAGE = 5 -- secondes

-- Met un texte en couleur (texte enrichi). Radiant : une couleur différente par lettre (arc-en-ciel)
local function colorer(texte, rarete)
	if rarete == "Radiant" then
		local morceaux = {}
		for i = 1, #texte do
			local teinte = Color3.fromHSV((i - 1) / #texte, 0.6, 1)
			table.insert(morceaux, string.format('<font color="#%s">%s</font>', teinte:ToHex(), texte:sub(i, i)))
		end
		return table.concat(morceaux)
	end
	local couleur = Donnees.rarete(rarete).couleur:Lerp(Color3.new(1, 1, 1), 0.3) -- un peu éclaircie pour être lisible
	return string.format('<font color="#%s">%s</font>', couleur:ToHex(), texte)
end

-- Bannière : pastille chocolat (style StyleUI) centrée en haut de l'écran.
-- Fond foncé (pas crème) : les textes colorés (raretés, rouge des erreurs) restent bien lisibles.
local gui = Instance.new("ScreenGui")
gui.Name = "Annonces"
gui.ResetOnSpawn = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local banniere = S.texte(gui, "", 22, S.BLANC)
banniere.AnchorPoint = Vector2.new(0.5, 0)
banniere.Position = UDim2.new(0.5, 0, 0, 10)
banniere.Size = UDim2.fromOffset(0, 40)
banniere.AutomaticSize = Enum.AutomaticSize.X
banniere.BackgroundColor3 = S.CHOCO
banniere.RichText = true
banniere.Visible = false
S.coin(banniere, 20)
local bord = S.contour(banniere, 3, S.CARAMEL)
local marge = Instance.new("UIPadding")
marge.PaddingLeft = UDim.new(0, 18)
marge.PaddingRight = UDim.new(0, 18)
marge.Parent = banniere
local echelle = Instance.new("UIScale")
echelle.Parent = banniere

local numero = 0 -- évite qu'une ancienne annonce cache la nouvelle

local function fondu(visible)
	local info = TweenInfo.new(0.3)
	TweenService:Create(banniere, info, {
		TextTransparency = visible and 0 or 1,
		BackgroundTransparency = visible and 0.08 or 1,
	}):Play()
	TweenService:Create(bord, info, { Transparency = visible and 0 or 1 }):Play()
	if visible then -- arrive en rebondissant
		echelle.Scale = 0.7
		S.anim(echelle, { Scale = 1 }, 0.35, Enum.EasingStyle.Back)
	end
end

-- Affiche un texte en haut de l'écran quelques secondes
local function afficherBanniere(texte)
	numero += 1
	local monNumero = numero
	banniere.Text = texte
	banniere.TextTransparency = 1
	banniere.BackgroundTransparency = 1
	bord.Transparency = 1
	banniere.Visible = true
	fondu(true)
	task.wait(DUREE_AFFICHAGE)
	if numero == monNumero then
		fondu(false)
		task.wait(0.4)
		if numero == monNumero then
			banniere.Visible = false
		end
	end
end

annonce.OnClientEvent:Connect(function(nomBonbon, rarete)
	local texte = string.format("A %s pack appeared: <b>%s</b>!", colorer(rarete, rarete), nomBonbon)

	-- 1) dans le chat
	local canaux = TextChatService:FindFirstChild("TextChannels")
	local general = canaux and canaux:FindFirstChild("RBXGeneral")
	if general then
		general:DisplaySystemMessage(texte)
	end

	-- 2) en haut de l'écran
	afficherBanniere(texte)
end)

-- Messages pour moi seul (achat réussi, pas assez d'argent) : bannière uniquement
messageJoueur.OnClientEvent:Connect(afficherBanniere)
