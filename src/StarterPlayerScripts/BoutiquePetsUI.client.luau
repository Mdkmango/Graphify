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

local arcEnCiel = Instance.new("UIGradient") -- pour les pets Radiant
arcEnCiel.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 120, 150)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 230, 120)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(130, 230, 150)), ColorSequenceKeypoint.new(0.75, Color3.fromRGB(120, 190, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 140, 255)),
})

local gui = Instance.new("ScreenGui")
gui.Name = "BoutiquePets"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local fenetre, contenu, fermer = S.fenetre(gui, "PET SHOP", S.ROSE, 640, 370)
local TACTILE = game:GetService("UserInputService").PreferredInput == Enum.PreferredInput.Touch

-- en haut : temps avant le prochain stock
local minuteur = S.texte(contenu, "", 20, S.fonce(S.CREME_FONCE, 0.55))
minuteur.Size = UDim2.new(1, 0, 0, 24)

-- les œufs côte à côte
local liste = Instance.new("Frame")
liste.Position = UDim2.fromOffset(0, 32)
liste.Size = UDim2.new(1, 0, 1, -32)
liste.BackgroundTransparency = 1
liste.Parent = contenu
local rangement = Instance.new("UIListLayout")
rangement.FillDirection = Enum.FillDirection.Horizontal
rangement.HorizontalAlignment = Enum.HorizontalAlignment.Center
rangement.Padding = UDim.new(0, 12)
rangement.SortOrder = Enum.SortOrder.LayoutOrder
rangement.Parent = liste
local marge = Instance.new("UIPadding") -- de la place pour les contours épais
marge.PaddingTop = UDim.new(0, 6)
marge.Parent = liste
local majBoutons = {} -- une fonction par carte

---------------------------------------------------------------- la bulle des chances (pets + % de l'œuf)
-- Sa propre couche, au-dessus de la boutique (règle vault : un seul exemplaire, gardé dans l'écran).
-- PC : apparaît après 0,4 s de survol de l'œuf. Téléphone : un appui sur l'œuf l'ouvre / la ferme,
-- un appui ailleurs la ferme. Les chances viennent de DonneesPets, la même table que le tirage du serveur.

local guiBulle = Instance.new("ScreenGui")
guiBulle.Name = "ChancesOeuf"
guiBulle.ResetOnSpawn = false
guiBulle.DisplayOrder = 15
guiBulle.Parent = gui.Parent
local bulle = Instance.new("Frame")
bulle.Visible = false
bulle.BackgroundColor3 = S.CHOCO
bulle.BackgroundTransparency = 0.05
bulle.Parent = guiBulle
S.coin(bulle, 14)
local bordBulle = S.contour(bulle, 3, S.BLANC)
local LARGEUR_BULLE, LIGNE = 240, 24
local oeufAffiche, boutonAffiche -- l'œuf dont la bulle est ouverte, et son image

local function cacher()
	bulle.Visible = false
	oeufAffiche, boutonAffiche = nil, nil
end

local function montrer(oeuf, bouton)
	for _, x in bulle:GetChildren() do
		if x:IsA("TextLabel") then x:Destroy() end
	end
	bordBulle.Color = oeuf.couleur
	local titre = S.texte(bulle, oeuf.nom .. " odds", 18, S.BLANC)
	titre.Position = UDim2.fromOffset(12, 8)
	titre.Size = UDim2.new(1, -24, 0, 22)
	local noms = {}
	for nomPet in oeuf.chances do table.insert(noms, nomPet) end
	table.sort(noms, function(a, b) return oeuf.chances[a] > oeuf.chances[b] end)
	for k, nomPet in noms do
		local y = 34 + (k - 1) * LIGNE
		local rarete = DonneesPets.pet(nomPet).rarete
		local nom = S.texte(bulle, nomPet, 16, couleurRarete(rarete):Lerp(S.BLANC, 0.25)) -- éclairci : lisible sur le chocolat
		nom.Position = UDim2.fromOffset(12, y)
		nom.Size = UDim2.new(1, -80, 0, LIGNE)
		nom.TextXAlignment = Enum.TextXAlignment.Left
		if rarete == "Radiant" then
			nom.TextColor3 = S.BLANC
			arcEnCiel:Clone().Parent = nom
		end
		local pourcent = S.texte(bulle, tostring(oeuf.chances[nomPet]) .. "%", 16, S.BLANC)
		pourcent.Position = UDim2.new(1, -72, 0, y)
		pourcent.Size = UDim2.fromOffset(60, LIGNE)
		pourcent.TextXAlignment = Enum.TextXAlignment.Right
	end
	local hauteur = 34 + #noms * LIGNE + 10
	bulle.Size = UDim2.fromOffset(LARGEUR_BULLE, hauteur)
	-- à droite de l'œuf, sinon à gauche, toujours dans l'écran
	local ecran = guiBulle.AbsoluteSize
	local p, t = bouton.AbsolutePosition, bouton.AbsoluteSize
	local x = p.X + t.X + 10
	if x + LARGEUR_BULLE > ecran.X - 6 then x = p.X - LARGEUR_BULLE - 10 end
	x = math.clamp(x, 6, math.max(6, ecran.X - LARGEUR_BULLE - 6))
	local y = math.clamp(p.Y, 6, math.max(6, ecran.Y - hauteur - 6))
	bulle.Position = UDim2.fromOffset(x, y)
	bulle.Visible = true
	oeufAffiche, boutonAffiche = oeuf, bouton
end

if TACTILE then
	-- un appui ailleurs que sur l'œuf affiché ferme la bulle
	game:GetService("UserInputService").InputBegan:Connect(function(entree)
		if entree.UserInputType ~= Enum.UserInputType.Touch or not boutonAffiche then return end
		local p, t = boutonAffiche.AbsolutePosition, boutonAffiche.AbsoluteSize
		local pos = entree.Position
		if pos.X < p.X or pos.X > p.X + t.X or pos.Y < p.Y or pos.Y > p.Y + t.Y then cacher() end
	end)
end
gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if not gui.Enabled then cacher() end
end)

---------------------------------------------------------------- les cartes des œufs

for i, oeuf in DonneesPets.Oeufs do
	local carte = S.carte(liste, oeuf.couleur:Lerp(S.BLANC, 0.2))
	carte.LayoutOrder = i
	carte.Size = UDim2.new(1 / #DonneesPets.Oeufs, -8, 1, -10)

	-- l'œuf en 3D sur un fond de sa couleur : c'est aussi le bouton qui montre les chances
	local fondOeuf = Instance.new("TextButton")
	fondOeuf.Name = "Oeuf"
	fondOeuf.Text = ""
	fondOeuf.AutoButtonColor = false
	fondOeuf.Position = UDim2.fromOffset(10, 10)
	fondOeuf.Size = UDim2.new(1, -20, 0, 150)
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
	-- étiquette visible : on sait où regarder pour les chances (règle vault)
	local odds = S.pastille(fondOeuf, "🔍 Odds", S.fonce(oeuf.couleur, 0.1))
	odds.AnchorPoint = Vector2.new(0.5, 1)
	odds.Position = UDim2.new(0.5, 0, 1, -6)
	odds.ZIndex = 4

	if TACTILE then
		fondOeuf.Activated:Connect(function()
			if oeufAffiche == oeuf then cacher() else montrer(oeuf, fondOeuf) end
		end)
	else
		local attente
		fondOeuf.MouseEnter:Connect(function()
			attente = task.delay(0.4, montrer, oeuf, fondOeuf)
		end)
		fondOeuf.MouseLeave:Connect(function()
			if attente then task.cancel(attente) attente = nil end
			if oeufAffiche == oeuf then cacher() end
		end)
	end

	local nom = S.texte(carte, oeuf.nom, 22)
	nom.Position = UDim2.fromOffset(0, 166)
	nom.Size = UDim2.new(1, 0, 0, 26)

	local support, achat = S.bouton(carte, "$" .. formater(oeuf.prix), S.MENTHE, 24)
	support.Name = "Acheter"
	support.AnchorPoint = Vector2.new(0.5, 1)
	support.Position = UDim2.new(0.5, 0, 1, -10)
	support.Size = UDim2.new(1, -24, 0, 58)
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


---------------------------------------------------------------- la roue des pets
-- Une roue verticale (comme une machine à sous) fait défiler les pets de l'œuf et s'arrête sur le pet tiré
-- par le SERVEUR (le tirage est déjà fait : la roue n'est qu'un affichage). Le pet le plus rare de l'œuf
-- passe de temps en temps dans la roue, pour donner envie. Un clic pendant que la roue tourne la fait s'arrêter.
-- shortcut: ce "presque gagné" n'est permis (règles Roblox 2026, vault) que parce que les œufs s'achètent en Cash
-- sans lien avec les Robux. Si un jour du Cash se vend en Robux, il faudra enlever CHANCE_RARE_VOISIN.

local HAUTEUR_CASE = 96
local NB_CASES = 36
local GAGNANT = 32          -- la case où la roue s'arrête
local DUREE_ROUE = 4.5
local CHANCE_RARE_ROUE = 0.12  -- le plus rare apparaît au hasard dans la roue...
local CHANCE_RARE_VOISIN = 0.5 -- ... et souvent juste à côté de la case d'arrêt (s'il n'est pas gagné)

local sonTic = Instance.new("Sound")
sonTic.SoundId = "rbxasset://sounds/clickfast.wav"
sonTic.Volume = 0.35
sonTic.Parent = ecran
local sonGagne = Instance.new("Sound")
sonGagne.SoundId = "rbxasset://sounds/electronicpingshort.wav"
sonGagne.Volume = 0.6
sonGagne.Parent = ecran

-- un pet au hasard selon les chances de l'œuf (pour remplir la roue, pas pour le vrai tirage)
local function petAuHasard(oeuf)
	local r = math.random() * 100
	for nom, chance in oeuf.chances do
		r -= chance
		if r < 0 then return nom end
	end
	return (next(oeuf.chances))
end

local function plusRare(oeuf)
	local rare, mini = nil, math.huge
	for nom, chance in oeuf.chances do
		if chance < mini then rare, mini = nom, chance end
	end
	return rare
end

-- une case de la roue : le pet en 3D à gauche, son nom dans la couleur de sa rareté
local function creerCase(parent, nomPet, k)
	local infos = DonneesPets.pet(nomPet)
	local couleur = couleurRarete(infos.rarete)
	local case = Instance.new("Frame")
	case.Name = "Case" .. k
	case.BackgroundTransparency = 1
	case.AnchorPoint = Vector2.new(0.5, 0.5) -- rétrécit vers son centre (effet tambour)
	case.Position = UDim2.new(0.5, 0, 0, (k - 0.5) * HAUTEUR_CASE)
	case.Size = UDim2.new(1, 0, 0, HAUTEUR_CASE)
	case.Parent = parent
	Instance.new("UIScale").Parent = case
	local carte = S.carte(case, couleur)
	carte.AnchorPoint = Vector2.new(0.5, 0.5)
	carte.Position = UDim2.fromScale(0.5, 0.5)
	carte.Size = UDim2.new(1, -20, 1, -10)
	local fondModele = Instance.new("Frame")
	fondModele.Position = UDim2.fromOffset(6, 6)
	fondModele.Size = UDim2.new(0, HAUTEUR_CASE - 22, 1, -12)
	fondModele.BackgroundColor3 = couleur:Lerp(S.BLANC, 0.7)
	fondModele.Parent = carte
	S.coin(fondModele, 10)
	S.icone3D(fondModele, modeles.Pets[nomPet], Vector3.new(0.35, 0.2, -1))
	local nom = S.texte(carte, nomPet, 22, infos.rarete == "Radiant" and S.BLANC or couleur)
	nom.Position = UDim2.fromOffset(HAUTEUR_CASE - 8, 0)
	nom.Size = UDim2.new(1, -HAUTEUR_CASE, 1, 0)
	nom.TextXAlignment = Enum.TextXAlignment.Left
	nom.TextWrapped = true
	local contour = Instance.new("UIStroke")
	contour.Color = S.CHOCO
	contour.Thickness = 2
	contour.Parent = nom
	if infos.rarete == "Radiant" then arcEnCiel:Clone().Parent = nom end
	return case
end

local roue        -- le cadre de la roue (recréé à chaque ouverture)
local passer      -- true = le joueur a cliqué pour arrêter la roue tout de suite
local roueEnCours = false

-- Fait tourner la roue et attend qu'elle s'arrête sur nomPet
local function tournerRoue(oeuf, nomPet)
	-- les pets de la roue
	local rare = plusRare(oeuf)
	local cases = {}
	for k = 1, NB_CASES do
		cases[k] = math.random() < CHANCE_RARE_ROUE and rare or petAuHasard(oeuf)
	end
	cases[GAGNANT] = nomPet
	if nomPet ~= rare and math.random() < CHANCE_RARE_VOISIN then
		cases[GAGNANT + (math.random() < 0.5 and 1 or -1)] = rare
	end

	roue = Instance.new("Frame")
	roue.Name = "Roue"
	roue.AnchorPoint = Vector2.new(0.5, 0.5)
	roue.Position = UDim2.fromScale(0.5, 0.45)
	roue.Size = UDim2.fromOffset(330, HAUTEUR_CASE * 3)
	roue.BackgroundColor3 = S.CHOCO
	roue.ClipsDescendants = true
	roue.Parent = fond
	S.coin(roue, 18)
	S.contour(roue, 4, oeuf.couleur)
	local apparition = Instance.new("UIScale")
	apparition.Scale = 0.6
	apparition.Parent = roue
	S.anim(apparition, { Scale = 1 }, 0.35, Enum.EasingStyle.Back)

	local bande = Instance.new("Frame")
	bande.BackgroundTransparency = 1
	bande.Size = UDim2.new(1, 0, 0, NB_CASES * HAUTEUR_CASE)
	bande.Parent = roue
	local objets = {}
	for k, nom in cases do objets[k] = creerCase(bande, nom, k) end

	-- le cadre doré de la case du milieu, et deux flèches
	local viseur = Instance.new("Frame")
	viseur.AnchorPoint = Vector2.new(0.5, 0.5)
	viseur.Position = UDim2.fromScale(0.5, 0.5)
	viseur.Size = UDim2.new(1, -8, 0, HAUTEUR_CASE)
	viseur.BackgroundTransparency = 1
	viseur.ZIndex = 10
	viseur.Parent = roue
	S.coin(viseur, 14)
	local bordViseur = S.contour(viseur, 4, S.CARAMEL)
	for _, cote in { 0, 1 } do
		local fleche = S.texteContour(roue, cote == 0 and "▶" or "◀", 30, 2)
		fleche.AnchorPoint = Vector2.new(cote, 0.5)
		fleche.Position = UDim2.new(cote, cote == 0 and 2 or -2, 0.5, 0)
		fleche.Size = UDim2.fromOffset(24, 40)
		fleche.TextColor3 = S.CARAMEL
		fleche.ZIndex = 11
	end
	-- ombres en haut et en bas : effet de tambour qui tourne
	for _, haut in { true, false } do
		local ombre = Instance.new("Frame")
		ombre.AnchorPoint = Vector2.new(0, haut and 0 or 1)
		ombre.Position = UDim2.fromScale(0, haut and 0 or 1)
		ombre.Size = UDim2.new(1, 0, 0, HAUTEUR_CASE * 0.9)
		ombre.BackgroundColor3 = Color3.new(0, 0, 0)
		ombre.ZIndex = 9
		ombre.Parent = roue
		local d = Instance.new("UIGradient")
		d.Rotation = haut and 90 or -90
		d.Transparency = NumberSequence.new(0.25, 1)
		d.Parent = ombre
	end

	-- position de la bande pour que la case k soit au milieu
	local function yPour(k) return HAUTEUR_CASE - (k - 1) * HAUTEUR_CASE end
	local depart, arrivee = yPour(2), yPour(GAGNANT) + math.random(-20, 20) -- s'arrête pas toujours pile au centre...
	local t, derniere = 0, nil
	roueEnCours, passer = true, false
	while t < DUREE_ROUE and not passer do
		t += RunService.RenderStepped:Wait()
		local p = 1 - (1 - math.min(t / DUREE_ROUE, 1)) ^ 4 -- rapide au début, très lent à la fin
		local y = depart + (arrivee - depart) * p
		bande.Position = UDim2.fromOffset(0, y)
		-- tambour : les cases rétrécissent loin du centre
		for k, case in objets do
			local d = math.abs(((k - 1) * HAUTEUR_CASE + y) - HAUTEUR_CASE) / HAUTEUR_CASE
			case.UIScale.Scale = 1 - 0.12 * math.min(d, 2)
		end
		local caseAuCentre = math.floor((HAUTEUR_CASE - y) / HAUTEUR_CASE + 0.5)
		if caseAuCentre ~= derniere then
			derniere = caseAuCentre
			sonTic.PlaybackSpeed = 0.9 + math.random() * 0.2
			sonTic:Play()
		end
	end
	-- ... puis glisse doucement pile sur le pet gagné
	S.anim(bande, { Position = UDim2.fromOffset(0, yPour(GAGNANT)) }, 0.35, Enum.EasingStyle.Back)
	for k, case in objets do
		S.anim(case.UIScale, { Scale = k == GAGNANT and 1.08 or 0.88 }, 0.35)
	end
	roueEnCours = false
	sonGagne:Play()
	-- le cadre doré clignote sur le gagnant
	for _ = 1, 3 do
		bordViseur.Color = S.BLANC
		task.wait(0.12)
		bordViseur.Color = S.CARAMEL
		task.wait(0.12)
	end
	task.wait(0.3)
end

local fini = false
local rotation -- connexion qui fait tourner le pet

local function vider()
	if rotation then rotation:Disconnect() rotation = nil end
	for _, enfant in scene:GetChildren() do enfant:Destroy() end
	if roue then roue:Destroy() roue = nil end
end

fond.Activated:Connect(function()
	if roueEnCours then
		passer = true -- clic pendant la roue : elle s'arrête tout de suite
	elseif fini then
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

	-- 1) l'œuf saute, puis tremble de plus en plus fort
	local oeuf = apercu3D(scene, modeles.Oeufs[nomOeuf], 0)
	local base = oeuf:GetPivot()
	for k = 0, 10 do -- petit saut
		oeuf:PivotTo(base + Vector3.new(0, math.sin(k / 10 * math.pi) * 0.6, 0))
		task.wait(0.025)
	end
	for k = 1, 14 do
		local force = math.rad(4 + k * 1.6)
		oeuf:PivotTo(base * CFrame.Angles(0, 0, (k % 2 == 0) and force or -force))
		task.wait(0.09)
	end

	-- 2) éclair blanc, l'œuf disparaît, la roue tourne
	eclair.BackgroundTransparency = 0
	vider()
	TweenService:Create(eclair, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
	consigne.Text = "Click to stop"
	consigne.Visible = true
	tournerRoue(DonneesPets.oeuf(nomOeuf), nomPet)
	consigne.Visible = false

	-- 3) éclair, le pet apparaît et tourne sur lui-même
	eclair.BackgroundTransparency = 0
	vider()
	TweenService:Create(eclair, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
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
	consigne.Text = "Click to continue"
	consigne.Visible = true
end)
