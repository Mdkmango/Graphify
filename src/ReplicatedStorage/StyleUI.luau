-- StyleUI (côté joueur) : LE style commun de toutes les fenêtres et boutons du jeu (thème bonbon).
-- Ce que disent les recherches sur une UI "de qualité" :
--  - un seul style partout : mêmes coins arrondis, mêmes contours, mêmes couleurs, même police
--  - des boutons en relief : une "lèvre" plus foncée dessous qui s'enfonce au clic, un reflet brillant en haut
--  - un contour chocolat épais et des couleurs vives (style cartoon des simulateurs)
--  - des fenêtres crème avec une ombre et un bandeau de titre coloré qui dépasse en haut
--  - de vraies icônes (ici : les modèles 3D du jeu) plutôt que des emoji
--  - des réactions animées (survol, clic, apparition qui rebondit)

local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")

local S = {}

-- couleurs (toujours les mêmes partout)
S.CHOCO = Color3.fromRGB(62, 34, 26)          -- contours et textes
S.CREME = Color3.fromRGB(255, 246, 232)       -- fond des fenêtres
S.CREME_FONCE = Color3.fromRGB(246, 222, 192) -- zones creusées, bords des cartes
S.BLANC = Color3.new(1, 1, 1)
S.MENTHE = Color3.fromRGB(80, 210, 140)
S.ROSE = Color3.fromRGB(255, 120, 175)
S.CARAMEL = Color3.fromRGB(255, 170, 50)
S.CIEL = Color3.fromRGB(80, 170, 255)
S.VIOLET = Color3.fromRGB(165, 110, 255)
S.ROUGE = Color3.fromRGB(240, 75, 85)
S.GRIS = Color3.fromRGB(175, 165, 160)
S.VERT_PRIX = Color3.fromRGB(35, 150, 75)

S.POLICE = Enum.Font.FredokaOne    -- titres, boutons, chiffres
S.POLICE_TEXTE = Enum.Font.GothamBold -- petits textes (descriptions)

local LEVRE = 5 -- épaisseur (px) du dessous foncé des boutons

-- Les icônes 3D restent vides tant que le modèle n'a jamais été chargé (ex. un pet jamais vu en jeu) :
-- on charge tous les modèles une fois, en tâche de fond
task.spawn(function()
	local modeles = game:GetService("ReplicatedStorage"):WaitForChild("Modeles")
	pcall(game:GetService("ContentProvider").PreloadAsync, game:GetService("ContentProvider"), { modeles })
end)

function S.fonce(couleur, k)
	return couleur:Lerp(Color3.new(0, 0, 0), k or 0.3)
end

function S.coin(objet, rayon)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, rayon)
	c.Parent = objet
	return c
end

function S.contour(objet, epaisseur, couleur)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Thickness = epaisseur
	s.Color = couleur or S.CHOCO
	s.Parent = objet
	return s
end

function S.texte(parent, contenu, taille, couleur, police)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = police or S.POLICE
	t.Text = contenu
	t.TextSize = taille
	t.TextColor3 = couleur or S.CHOCO
	t.Parent = parent
	return t
end

-- texte blanc avec contour chocolat (titres, boutons) : lisible sur toutes les couleurs
function S.texteContour(parent, contenu, taille, epaisseur)
	local t = S.texte(parent, contenu, taille, S.BLANC)
	local s = Instance.new("UIStroke")
	s.Thickness = epaisseur or 2.5
	s.Color = S.CHOCO
	s.Parent = t
	return t
end

function S.anim(objet, proprietes, duree, style)
	local tween = TweenService:Create(objet, TweenInfo.new(duree or 0.15, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), proprietes)
	tween:Play()
	return tween
end

-- reflet brillant : une bande blanche qui s'efface vers le bas, sur le haut de l'objet
function S.reflet(parent, rayon)
	local r = Instance.new("Frame")
	r.Name = "Reflet"
	r.BackgroundColor3 = S.BLANC
	r.BorderSizePixel = 0
	r.Position = UDim2.fromOffset(5, 3)
	r.Size = UDim2.new(1, -10, 0.45, 0)
	r.ZIndex = 2
	r.Parent = parent
	S.coin(r, rayon)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Transparency = NumberSequence.new(0.45, 1)
	g.Parent = r
	return r
end

-- Bouton bonbon en relief. Renvoie (support, face) : on place / dimensionne le support, on écoute face.Activated.
-- contenu = texte du bouton (peut être "" si on met une icône dedans)
function S.bouton(parent, contenu, couleur, tailleTexte, rayon)
	rayon = rayon or 12
	local support = Instance.new("Frame")
	support.Name = "Bouton"
	support.BackgroundTransparency = 1
	support.Parent = parent
	local levre = Instance.new("Frame") -- le dessous plus foncé : donne l'épaisseur
	levre.Name = "Levre"
	levre.Position = UDim2.fromOffset(0, LEVRE)
	levre.Size = UDim2.new(1, 0, 1, -LEVRE)
	levre.BackgroundColor3 = S.fonce(couleur, 0.35)
	levre.Parent = support
	S.coin(levre, rayon)
	S.contour(levre, 3)
	local face = Instance.new("TextButton")
	face.Name = "Face"
	face.AutoButtonColor = false
	face.Text = ""
	face.Size = UDim2.new(1, 0, 1, -LEVRE)
	face.BackgroundColor3 = couleur
	face.Parent = support
	S.coin(face, rayon)
	S.contour(face, 3)
	local degrade = Instance.new("UIGradient") -- haut un peu plus clair que le bas
	degrade.Rotation = 90
	degrade.Color = ColorSequence.new(S.BLANC, Color3.fromRGB(222, 222, 222))
	degrade.Parent = face
	S.reflet(face, math.max(rayon - 4, 4))
	local t = S.texteContour(face, contenu, tailleTexte or 22)
	t.Name = "Texte"
	t.Size = UDim2.fromScale(1, 1)
	t.ZIndex = 3
	local echelle = Instance.new("UIScale")
	echelle.Parent = support

	local function enfoncer(bas)
		S.anim(face, { Position = UDim2.fromOffset(0, bas and LEVRE - 1 or 0) }, bas and 0.05 or 0.25, not bas and Enum.EasingStyle.Back or nil)
	end
	face.MouseEnter:Connect(function() S.anim(echelle, { Scale = 1.05 }, 0.2, Enum.EasingStyle.Back) end)
	face.MouseLeave:Connect(function()
		S.anim(echelle, { Scale = 1 })
		enfoncer(false)
	end)
	face.MouseButton1Down:Connect(function() enfoncer(true) end)
	face.MouseButton1Up:Connect(function() enfoncer(false) end)
	return support, face
end

-- change la couleur d'un bouton (ex. gris quand il n'y a rien à faire)
function S.colorer(support, couleur)
	support.Face.BackgroundColor3 = couleur
	support.Levre.BackgroundColor3 = S.fonce(couleur, 0.35)
end

-- Carte blanche (une ligne de liste, un article de boutique) avec un bord coloré
function S.carte(parent, couleurBord)
	local c = Instance.new("Frame")
	c.BackgroundColor3 = S.BLANC
	c.Parent = parent
	S.coin(c, 14)
	S.contour(c, 3, couleurBord or S.CREME_FONCE)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(S.BLANC, Color3.fromRGB(255, 243, 226))
	g.Parent = c
	return c
end

-- Petite étiquette arrondie colorée (rareté, "Equipped"…)
function S.pastille(parent, contenu, couleur)
	local p = S.texteContour(parent, contenu, 14, 1.5)
	p.BackgroundTransparency = 0
	p.BackgroundColor3 = couleur
	p.AutomaticSize = Enum.AutomaticSize.X
	p.Size = UDim2.fromOffset(0, 22)
	S.coin(p, 11)
	S.contour(p, 2)
	local marge = Instance.new("UIPadding")
	marge.PaddingLeft = UDim.new(0, 8)
	marge.PaddingRight = UDim.new(0, 8)
	marge.Parent = p
	return p
end

-- Icône 3D : copie des pièces d'un modèle (ou d'un objet) dans un ViewportFrame, bien cadrée
function S.icone3D(parent, modele, decalage)
	local vue = Instance.new("ViewportFrame")
	vue.Name = "Icone"
	vue.BackgroundTransparency = 1
	vue.Size = UDim2.fromScale(1, 1)
	vue.Ambient = Color3.fromRGB(205, 205, 205)
	vue.LightDirection = Vector3.new(-1, -1.5, -1)
	vue.ZIndex = 3
	vue.Parent = parent
	local copie = Instance.new("Model")
	for _, p in modele:GetDescendants() do
		if p:IsA("BasePart") then
			local c = p:Clone()
			-- le verre se voit très mal dans un ViewportFrame : on le montre en plastique
			if c.Material == Enum.Material.Glass then c.Material = Enum.Material.SmoothPlastic end
			for _, x in c:GetChildren() do
				if not x:IsA("SpecialMesh") then x:Destroy() end -- pas de particules, soudures, scripts…
			end
			c.Parent = copie
		end
	end
	if #copie:GetChildren() == 0 then return vue end
	copie.Parent = vue
	local centre, taille = copie:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local distance = taille.Magnitude / 2 / math.tan(math.rad(15)) * 0.85
	local direction = decalage or Vector3.new(0.35, 0.25, -0.9)
	camera.CFrame = CFrame.lookAt(centre.Position + direction.Unit * distance, centre.Position)
	camera.Parent = vue
	vue.CurrentCamera = camera
	return vue
end

-- Fenêtre crème avec ombre, contour chocolat, bandeau de titre coloré qui dépasse en haut et bouton X rond.
-- Renvoie (cadre, contenu, fermer) : contenu = la zone sous le bandeau, fermer = bouton X (écouter .Activated).
-- La fenêtre rétrécit toute seule sur un petit écran (téléphone).
function S.fenetre(gui, titre, couleur, largeur, hauteur)
	local cadre = Instance.new("Frame")
	cadre.Name = "Fenetre"
	cadre.AnchorPoint = Vector2.new(0.5, 0.5)
	cadre.Position = UDim2.fromScale(0.5, 0.5)
	cadre.Size = UDim2.fromOffset(largeur, hauteur)
	cadre.BackgroundTransparency = 1
	cadre.Parent = gui
	local ajuste = Instance.new("UIScale") -- petit écran : on réduit toute la fenêtre
	ajuste.Parent = cadre
	local function ajuster()
		local ecran = gui.AbsoluteSize
		if ecran.X > 0 then
			ajuste.Scale = math.min(1, (ecran.X - 20) / largeur, (ecran.Y - 40) / (hauteur + 40))
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajuster)
	ajuster()

	local boite = Instance.new("Frame") -- c'est elle qui rebondit à l'ouverture
	boite.Name = "Boite"
	boite.Size = UDim2.fromScale(1, 1)
	boite.BackgroundTransparency = 1
	boite.Parent = cadre
	Instance.new("UIScale").Parent = boite

	local ombre = Instance.new("Frame")
	ombre.Name = "Ombre"
	ombre.Position = UDim2.fromOffset(0, 8)
	ombre.Size = UDim2.fromScale(1, 1)
	ombre.BackgroundColor3 = S.CHOCO
	ombre.BackgroundTransparency = 0.5
	ombre.Parent = boite
	S.coin(ombre, 22)

	local fond = Instance.new("Frame")
	fond.Name = "Fond"
	fond.Size = UDim2.fromScale(1, 1)
	fond.BackgroundColor3 = S.CREME
	fond.Parent = boite
	S.coin(fond, 22)
	S.contour(fond, 4)
	local degrade = Instance.new("UIGradient")
	degrade.Rotation = 90
	degrade.Color = ColorSequence.new(S.BLANC, Color3.fromRGB(250, 236, 214))
	degrade.Parent = fond

	local contenu = Instance.new("Frame")
	contenu.Name = "Contenu"
	contenu.Position = UDim2.fromOffset(16, 40)
	contenu.Size = UDim2.new(1, -32, 1, -54)
	contenu.BackgroundTransparency = 1
	contenu.Parent = fond

	-- bandeau du titre : une pastille en relief qui chevauche le bord du haut (largeur = celle du titre)
	local largeurTitre = TextService:GetTextSize(titre, 32, S.POLICE, Vector2.new(1000, 100)).X + 72
	local bandeau = Instance.new("Frame")
	bandeau.Name = "Bandeau"
	bandeau.AnchorPoint = Vector2.new(0.5, 0.5)
	bandeau.Position = UDim2.new(0.5, 0, 0, 2)
	bandeau.Size = UDim2.fromOffset(largeurTitre, 56)
	bandeau.BackgroundTransparency = 1
	bandeau.ZIndex = 5
	bandeau.Parent = boite
	local levre = Instance.new("Frame")
	levre.Position = UDim2.fromOffset(0, LEVRE)
	levre.Size = UDim2.new(1, 0, 1, -LEVRE)
	levre.BackgroundColor3 = S.fonce(couleur, 0.35)
	levre.ZIndex = 5
	levre.Parent = bandeau
	S.coin(levre, 18)
	S.contour(levre, 4)
	local dessus = Instance.new("Frame")
	dessus.Size = UDim2.new(1, 0, 1, -LEVRE)
	dessus.BackgroundColor3 = couleur
	dessus.ZIndex = 6
	dessus.Parent = bandeau
	S.coin(dessus, 18)
	S.contour(dessus, 4)
	S.reflet(dessus, 12).ZIndex = 7
	local nom = S.texteContour(dessus, titre, 32, 3)
	nom.Name = "Titre"
	nom.Size = UDim2.fromScale(1, 1)
	nom.ZIndex = 8

	local supportX, fermer = S.bouton(boite, "X", S.ROUGE, 26, 25)
	supportX.Name = "Fermer"
	supportX.AnchorPoint = Vector2.new(0.5, 0.5)
	supportX.Position = UDim2.new(1, -8, 0, 8)
	supportX.Size = UDim2.fromOffset(50, 55)
	supportX.ZIndex = 8
	return cadre, contenu, fermer
end

-- Apparition qui rebondit (à l'ouverture d'une fenêtre)
function S.apparaitre(cadre)
	local echelle = cadre.Boite.UIScale
	echelle.Scale = 0.6
	S.anim(echelle, { Scale = 1 }, 0.35, Enum.EasingStyle.Back)
end

-- Fenêtre "SURE?" par-dessus un voile sombre (vendre un pet, retirer un arbre…).
-- texteOui = texte du bouton qui confirme. Renvoie demander(message, action) et fermer()
function S.confirmation(gui, texteOui)
	local voile = Instance.new("TextButton") -- bloque les clics derrière
	voile.Name = "Voile"
	voile.Position = UDim2.fromOffset(0, -60)
	voile.Size = UDim2.new(1, 0, 1, 60)
	voile.BackgroundColor3 = Color3.new(0, 0, 0)
	voile.BackgroundTransparency = 0.5
	voile.AutoButtonColor = false
	voile.Text = ""
	voile.Visible = false
	voile.Parent = gui
	local boite, contenu, fermerBoite = S.fenetre(gui, "SURE?", S.ROSE, 380, 230)
	boite.Name = "Confirmation"
	boite.Visible = false
	local question = S.texte(contenu, "", 21)
	question.Size = UDim2.new(1, 0, 0, 100)
	question.TextWrapped = true
	question.RichText = true
	local supportOui, oui = S.bouton(contenu, texteOui, S.MENTHE, 24)
	supportOui.Name = "Oui"
	supportOui.AnchorPoint = Vector2.new(0, 1)
	supportOui.Position = UDim2.new(0, 0, 1, 0)
	supportOui.Size = UDim2.new(0.5, -6, 0, 54)
	local supportNon, non = S.bouton(contenu, "Cancel", S.GRIS, 24)
	supportNon.Name = "Non"
	supportNon.AnchorPoint = Vector2.new(1, 1)
	supportNon.Position = UDim2.new(1, 0, 1, 0)
	supportNon.Size = UDim2.new(0.5, -6, 0, 54)

	-- Par-dessus tout le reste : les ScreenGui du jeu sont en ZIndex « Global » (un ZIndex compte pour tout
	-- l'écran), donc le voile doit être au-dessus des autres fenêtres et la boîte au-dessus du voile.
	voile.ZIndex = 20
	boite.ZIndex = 21
	for _, o in boite:GetDescendants() do
		if o:IsA("GuiObject") then o.ZIndex += 21 end
	end

	local aConfirmer -- lancée si le joueur dit oui
	local function montrer(visible)
		voile.Visible = visible
		boite.Visible = visible
		if visible then S.apparaitre(boite) end
	end
	local function fermer()
		montrer(false)
		aConfirmer = nil
	end
	oui.Activated:Connect(function()
		local action = aConfirmer
		fermer()
		if action then action() end
	end)
	non.Activated:Connect(fermer)
	fermerBoite.Activated:Connect(fermer)
	return function(message, action)
		question.Text = message
		aConfirmer = action
		montrer(true)
	end, fermer
end

return S
