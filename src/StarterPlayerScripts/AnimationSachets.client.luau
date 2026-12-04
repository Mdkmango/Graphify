-- AnimationSachets (CLIENT)
-- Ce qui se voit seulement chez ce joueur (rien n'est envoyé au serveur) :
-- les sachets du tapis lévitent et tournent lentement, avec une carte "nom + rareté + prix"
-- qui apparaît à la sortie de l'usine, et quelques étincelles. Le serveur (TapisRoulant) ne fait que les faire avancer.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Donnees = require(ReplicatedStorage.DonneesBonbons)
local formater = require(ReplicatedStorage.FormatNombre)
local S = require(ReplicatedStorage.StyleUI)

local tapisRoulant = workspace:WaitForChild("TapisRoulant")
local dossier = tapisRoulant:WaitForChild("Sachets")

local HAUTEUR = 0.7          -- studs au-dessus du tapis
local AMPLITUDE = 0.25       -- studs de haut en bas
local VITESSE_ROTATION = 0.8 -- radians par seconde (un tour en ~8 s)
local RANG_BRILLANCE = 4     -- à partir d'Epic, un reflet passe sur la carte
local LARGEUR_CARTE = 6      -- studs : taille fixe dans le monde, la carte rapetisse avec la distance
local CARTE_PX = Vector2.new(210, 84) -- dessin de la carte (en pixels), agrandi ou réduit pour faire LARGEUR_CARTE
local VERT = Color3.fromRGB(110, 235, 120)
local ARC_EN_CIEL = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 80)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 230, 120)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(90, 160, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 110, 255)),
})

-- la carte n'apparaît qu'une fois le sachet sorti de l'usine (sinon les cartes s'empilent à l'entrée)
local SORTIE_X = tapisRoulant:GetAttribute("SortieUsine") or -math.huge -- calculée par le serveur (TapisRoulant)

local animes = {} -- [soudure] = infos du sachet (pas de table "faible" : Roblox peut y perdre des instances encore vivantes)

local function texte(parent, contenu, taille, couleur, y)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, -16, 0, taille + 4)
	t.Position = UDim2.fromOffset(8, y)
	t.Font = S.POLICE
	t.TextSize = taille -- taille fixe : le contour reste fin (règle vault : ~7 % de la taille du texte)
	t.TextColor3 = couleur
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.Text = contenu
	t.ZIndex = 3
	local contour = Instance.new("UIStroke")
	contour.Thickness = 1.5
	contour.Color = S.CHOCO
	contour.Parent = t
	t.Parent = parent
	return t
end

local function arcEnCiel(parent)
	local g = Instance.new("UIGradient")
	g.Color = ARC_EN_CIEL
	g.Parent = parent
	return g
end

local function creerCarte(ancre, sachet, bonbon, rarete, rang)
	local g = Instance.new("BillboardGui")
	g.Size = UDim2.fromScale(LARGEUR_CARTE, LARGEUR_CARTE * CARTE_PX.Y / CARTE_PX.X)
	g.StudsOffsetWorldSpace = Vector3.new(0, sachet:GetExtentsSize().Y / 2 + HAUTEUR + 2.2, 0)
	g.MaxDistance = 90
	g.LightInfluence = 0
	g.Enabled = false
	g.Adornee = ancre

	-- cadre dessiné en pixels, mis à la taille de la carte à l'écran à chaque image (texte et contours suivent)
	local cadre = Instance.new("Frame")
	cadre.BackgroundTransparency = 1
	cadre.AnchorPoint = Vector2.new(0.5, 0.5)
	cadre.Position = UDim2.fromScale(0.5, 0.5)
	cadre.Size = UDim2.fromOffset(CARTE_PX.X, CARTE_PX.Y)
	cadre.Parent = g
	local taille = Instance.new("UIScale")
	taille.Parent = cadre

	local racine = Instance.new("Frame") -- tout le contenu, pour l'animation d'apparition
	racine.BackgroundTransparency = 1
	racine.Size = UDim2.fromScale(1, 1)
	racine.Parent = cadre
	local echelle = Instance.new("UIScale")
	echelle.Scale = 0
	echelle.Parent = racine

	-- carte chocolat bordée de la couleur de la rareté
	local carte = Instance.new("Frame")
	carte.Position = UDim2.fromOffset(0, 14)
	carte.Size = UDim2.new(1, 0, 1, -14)
	carte.BackgroundColor3 = S.CHOCO
	carte.BackgroundTransparency = 0.08
	carte.Parent = racine
	S.coin(carte, 14)
	local bord = S.contour(carte, 3, rarete.couleur)
	local fond = Instance.new("UIGradient") -- haut un peu plus clair
	fond.Rotation = 90
	fond.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170))
	fond.Parent = carte

	local nom = texte(carte, bonbon.nom .. " Pack", 20, rarete.couleur, 12)
	texte(carte, formater(bonbon.prix) .. " Cash", 19, VERT, 38)

	-- pastille de rareté à cheval sur le haut de la carte
	local pastille = S.pastille(racine, string.upper(rarete.nom), rarete.couleur)
	pastille.AnchorPoint = Vector2.new(0.5, 0.5)
	pastille.Position = UDim2.new(0.5, 0, 0, 14)
	pastille.ZIndex = 4

	local infos = { decalage = math.random() * math.pi * 2, ancre = ancre, gui = g, echelle = echelle, taille = taille }
	if bonbon.rarete == "Radiant" then
		nom.TextColor3 = S.BLANC
		infos.degrades = { arcEnCiel(nom), arcEnCiel(bord) }
		pastille.BackgroundColor3 = S.VIOLET
	end
	if rang >= RANG_BRILLANCE then
		-- reflet blanc qui traverse la carte de temps en temps
		local brillance = Instance.new("Frame")
		brillance.Size = UDim2.fromScale(1, 1)
		brillance.BackgroundColor3 = S.BLANC
		brillance.ZIndex = 2
		brillance.Parent = carte
		S.coin(brillance, 14)
		local d = Instance.new("UIGradient")
		d.Rotation = 20
		d.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 1),
			NumberSequenceKeypoint.new(0.5, 0.75),
			NumberSequenceKeypoint.new(0.55, 1), NumberSequenceKeypoint.new(1, 1),
		})
		d.Parent = brillance
		infos.brillance = d
	end
	g.Parent = ancre
	return infos
end

local function preparer(sachet)
	-- acheté par ce joueur : le sachet disparaît chez lui seulement (les autres peuvent encore l'acheter)
	local cle = "Achete_" .. game:GetService("Players").LocalPlayer.UserId
	if sachet:GetAttribute(cle) then sachet:Destroy() return end
	sachet:GetAttributeChangedSignal(cle):Connect(function()
		if sachet:GetAttribute(cle) then sachet:Destroy() end -- effacée = achat refusé (pas assez de Cash)
	end)
	local ancre = sachet:WaitForChild("Ancre", 5)
	local soudure = ancre and ancre:WaitForChild("Flottement", 5)
	local bonbon = Donnees.bonbon(sachet.Name)
	if not soudure or not bonbon then return end
	local rarete = Donnees.rarete(bonbon.rarete)
	local rang = table.find(Donnees.Raretes, rarete) or 1

	local infos = creerCarte(ancre, sachet, bonbon, rarete, rang)

	-- étincelles de la couleur de la rareté, plus nombreuses quand c'est rare
	local e = Instance.new("ParticleEmitter")
	e.Color = bonbon.rarete == "Radiant" and ARC_EN_CIEL or ColorSequence.new(rarete.couleur)
	e.Rate = 2 + rang * 2
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Speed = NumberRange.new(2, 3.5) -- sortent du sachet pour être vues
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new(0.2)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Parent = soudure.Part1

	animes[soudure] = infos
end

dossier.ChildAdded:Connect(function(s) task.spawn(preparer, s) end)
for _, s in dossier:GetChildren() do task.spawn(preparer, s) end

local APPARITION = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for soudure, infos in animes do
		if not soudure.Parent then
			animes[soudure] = nil
			continue
		end
		local d = infos.decalage
		soudure.C0 = CFrame.new(0, HAUTEUR + math.sin(t * 2 + d) * AMPLITUDE, 0) * CFrame.Angles(0, t * VITESSE_ROTATION + d, 0)
		if not infos.gui.Enabled and infos.ancre.Position.X > SORTIE_X then
			infos.gui.Enabled = true
			TweenService:Create(infos.echelle, APPARITION, { Scale = 1 }):Play()
		end
		if infos.gui.Enabled then
			infos.taille.Scale = infos.gui.AbsoluteSize.X / CARTE_PX.X
		end
		if infos.degrades then
			for _, g in infos.degrades do g.Rotation = (t * 90) % 360 end
		end
		if infos.brillance then
			-- un passage toutes les ~3 s
			infos.brillance.Offset = Vector2.new(((t + d) % 3) / 3 * 2.4 - 1.2, 0)
		end
	end
end)
