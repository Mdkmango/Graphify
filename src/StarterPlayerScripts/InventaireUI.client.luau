-- InventaireUI (côté joueur) : inventaire (barre de 9 cases + grande grille), au style bonbon du jeu (StyleUI).
--  - une barre de 9 cases en bas (touches 1 à 9 pour prendre / ranger un objet)
--  - une grille qui s'ouvre avec B ou ² (sur mobile : le bouton "Inventory" à gauche), avec des filtres :
--    All / Tools / Pets (+ œufs) / Candies (+ sachets) et une recherche par nom
--  - cliquer sur une case = prendre l'objet en main (re-cliquer = le ranger)
--  - glisser une case de la grille sur la barre = la mettre dans la barre ; glisser entre 2 cases de
--    la barre = les échanger ; glisser une case de la barre dans la grille = l'enlever de la barre
--  - un objet est SOIT dans la barre, SOIT dans la grille (jamais les deux)
--  - un pet tenu en main : clic = l'équiper (il suit le joueur et donne son bonus) ou le ranger
-- Ce script ne fait qu'AFFICHER : les objets (Tools) sont créés et vérifiés par le serveur (Economie).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local joueur = Players.LocalPlayer
local gererPet = ReplicatedStorage:WaitForChild("GererPet")
local formater = require(ReplicatedStorage:WaitForChild("FormatNombre"))
local S = require(ReplicatedStorage:WaitForChild("StyleUI"))

-- on cache l'inventaire officiel de Roblox : celui-ci le remplace
task.spawn(function()
	for _ = 1, 20 do
		if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false) then break end
		task.wait(0.5)
	end
end)

local NB_CASES = 9
local CASE = 64      -- taille d'une case (px) : assez grand pour un doigt
local ECART = 7
local OR = Color3.fromRGB(255, 200, 60) -- contour de l'objet tenu en main

-- Filtres : quels genres d'objets chaque onglet montre
local FILTRES = {
	{ titre = "All" },
	{ titre = "Tools", genres = { outils = true } },
	{ titre = "Pets", genres = { pets = true, oeufs = true } },
	{ titre = "Candies", genres = { bonbons = true, packs = true } },
}
local ORDRE = { outils = 1, pets = 2, oeufs = 3, packs = 4, bonbons = 5 } -- ordre dans la grille

local filtreActif = FILTRES[1]
-- La barre retient une "clé" par case (genre + id ou nom) plutôt que l'objet lui-même :
-- le serveur recrée les objets à chaque réapparition, la clé reste la même.
local barre = {}   -- [1..9] = clé de l'objet dans cette case
local connus = {}  -- [clé] = true : objets déjà vus (un nouvel objet va tout seul dans une case libre, pas les autres)
local parCle = {}  -- [clé] = Tool actuel
local glisse        -- l'objet qu'on est en train de glisser : { outil, source = n° de case ou nil, debut, actif, fantome }
local vientDeGlisser = false

local function cle(outil)
	return outil:GetAttribute("Genre") .. "|" .. tostring(outil:GetAttribute("Id") or outil:GetAttribute("Nom"))
end

-- Case de la barre qui contient cette clé. (Pas table.find : la barre a des trous et
-- table.find s'arrête au premier trou, ce qui mettait le même objet dans plusieurs cases.)
local function caseDe(k)
	for i = 1, NB_CASES do
		if barre[i] == k then return i end
	end
end

---------------------------------------------------------------- l'écran

local gui = Instance.new("ScreenGui")
gui.Name = "Inventaire"
gui.ResetOnSpawn = false
gui.Parent = joueur:WaitForChild("PlayerGui")

-- bouton seulement sur téléphone / tablette (pas de clavier pour B ou ²) : à droite, juste au-dessus du compteur d'argent (CompteurArgent)
local supportOuvrir, ouvrir = S.bouton(gui, "Inventory", S.VIOLET, 20, 16)
supportOuvrir.Name = "Ouvrir"
supportOuvrir.AnchorPoint = Vector2.new(1, 1)
supportOuvrir.Position = UDim2.new(1, -14, 1, -(180 + 52 + 10)) -- 52 = hauteur du compteur, 10 = écart
supportOuvrir.Size = UDim2.fromOffset(128, 58)
supportOuvrir.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch

local largeur = NB_CASES * CASE + (NB_CASES - 1) * ECART

-- la barre du bas
local cadreBarre = Instance.new("Frame")
cadreBarre.Name = "Barre"
cadreBarre.AnchorPoint = Vector2.new(0.5, 1)
cadreBarre.Position = UDim2.new(0.5, 0, 1, -10)
cadreBarre.Size = UDim2.fromOffset(largeur, CASE)
cadreBarre.BackgroundTransparency = 1
cadreBarre.Parent = gui
if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
	-- téléphone : barre un peu plus petite (le glisser-déposer lit les tailles à l'écran, il suit tout seul)
	local echelleBarre = Instance.new("UIScale")
	echelleBarre.Scale = 0.8
	echelleBarre.Parent = cadreBarre
end

-- la grille (au-dessus de la barre) : fenêtre crème comme les autres
local panneau = Instance.new("Frame")
panneau.Name = "Grille"
panneau.AnchorPoint = Vector2.new(0.5, 1)
panneau.Position = UDim2.new(0.5, 0, 1, -(10 + CASE + 16))
panneau.Size = UDim2.fromOffset(largeur + 32, 360)
panneau.BackgroundColor3 = S.CREME
panneau.Visible = false
panneau.Parent = gui
S.coin(panneau, 20)
S.contour(panneau, 4)
local degrade = Instance.new("UIGradient")
degrade.Rotation = 90
degrade.Color = ColorSequence.new(S.BLANC, Color3.fromRGB(250, 236, 214))
degrade.Parent = panneau

local boutonsFiltres = {} -- [filtre] = support du bouton (pour le colorer)
for i, f in FILTRES do
	local support, face = S.bouton(panneau, f.titre, S.GRIS, 19, 12)
	support.Name = f.titre
	support.Position = UDim2.fromOffset(14 + (i - 1) * 98, 12)
	support.Size = UDim2.fromOffset(90, 44)
	boutonsFiltres[f] = support
end

local recherche = Instance.new("TextBox")
recherche.Name = "Recherche"
recherche.AnchorPoint = Vector2.new(1, 0)
recherche.Position = UDim2.new(1, -14, 0, 14)
recherche.Size = UDim2.fromOffset(170, 36)
recherche.BackgroundColor3 = S.BLANC
recherche.Font = S.POLICE
recherche.PlaceholderText = "🔍 Search"
recherche.PlaceholderColor3 = Color3.fromRGB(180, 160, 150)
recherche.Text = ""
recherche.TextColor3 = S.CHOCO
recherche.TextSize = 18
recherche.ClearTextOnFocus = false
recherche.Parent = panneau
S.coin(recherche, 12)
S.contour(recherche, 3)

-- zone creusée où défilent les objets
local creux = Instance.new("Frame")
creux.Position = UDim2.fromOffset(12, 66)
creux.Size = UDim2.new(1, -24, 1, -78)
creux.BackgroundColor3 = S.CREME_FONCE
creux.Parent = panneau
S.coin(creux, 14)

local grille = Instance.new("ScrollingFrame")
grille.Position = UDim2.fromOffset(4, 4)
grille.Size = UDim2.new(1, -6, 1, -8)
grille.BackgroundTransparency = 1
grille.BorderSizePixel = 0
grille.ScrollBarThickness = 6
grille.ScrollBarImageColor3 = S.CHOCO
grille.AutomaticCanvasSize = Enum.AutomaticSize.Y
grille.CanvasSize = UDim2.new()
grille.Parent = creux
local margeGrille = Instance.new("UIPadding") -- de la place pour les contours épais
margeGrille.PaddingTop = UDim.new(0, 6)
margeGrille.PaddingLeft = UDim.new(0, 6)
margeGrille.Parent = grille
local rangement = Instance.new("UIGridLayout")
rangement.CellSize = UDim2.fromOffset(CASE, CASE)
rangement.CellPadding = UDim2.fromOffset(ECART + 1, ECART + 1)
rangement.SortOrder = Enum.SortOrder.LayoutOrder
rangement.Parent = grille

local vide = S.texte(creux, "", 19, S.fonce(S.CREME_FONCE, 0.45)) -- dans le creux, pas la grille (sinon il est rangé comme une case)
vide.Size = UDim2.fromScale(1, 1)

-- bulle avec le nom de l'objet survolé
local bulle = S.texte(gui, "", 17)
bulle.Name = "Bulle"
bulle.AutomaticSize = Enum.AutomaticSize.X
bulle.Size = UDim2.fromOffset(0, 30)
bulle.BackgroundTransparency = 0
bulle.BackgroundColor3 = S.CREME
bulle.AnchorPoint = Vector2.new(0.5, 1)
bulle.Visible = false
bulle.ZIndex = 20
S.coin(bulle, 10)
S.contour(bulle, 3)
local margeBulle = Instance.new("UIPadding")
margeBulle.PaddingLeft = UDim.new(0, 10)
margeBulle.PaddingRight = UDim.new(0, 10)
margeBulle.Parent = bulle

---------------------------------------------------------------- les objets

local function objetsPossedes()
	local liste = {}
	for _, conteneur in { joueur:FindFirstChild("Backpack"), joueur.Character } do
		for _, outil in conteneur and conteneur:GetChildren() or {} do
			if outil:IsA("Tool") and outil:GetAttribute("Genre") then table.insert(liste, outil) end
		end
	end
	return liste
end

local function tenu(outil)
	return outil.Parent == joueur.Character
end

-- prendre en main / ranger
local function basculerMain(outil)
	local humanoide = joueur.Character and joueur.Character:FindFirstChildOfClass("Humanoid")
	if not humanoide or not outil then return end
	if tenu(outil) then humanoide:UnequipTools() else humanoide:EquipTool(outil) end
end

-- petit texte en bas à droite de la case
local function detail(outil)
	local genre = outil:GetAttribute("Genre")
	if genre == "bonbons" then return string.format("%.2fx", outil:GetAttribute("Taille") or 1) end
	if genre == "pets" then return string.format("%.1fkg", outil:GetAttribute("Poids") or 0) end
	local n = outil:GetAttribute("Nombre") or 1
	return n > 1 and ("x" .. formater(n)) or ""
end

-- Icône 3D : les pièces de l'objet lui-même (on voit ses mutations, sa couleur…)
local function apercu(parent, outil)
	local vue = S.icone3D(parent, outil)
	vue.Position = UDim2.fromOffset(5, 5)
	vue.Size = UDim2.new(1, -10, 1, -10)
	if #vue:GetChildren() == 0 then -- pas de modèle : on écrit le nom
		local t = S.texte(parent, outil.Name, 12)
		t.Size = UDim2.fromScale(1, 1)
		t.TextWrapped = true
		t.ZIndex = 3
	end
end

-- Une case (dans la barre ou la grille). numero = touche 1-9 pour la barre
local function creerCase(parent, outil, numero, ordre)
	local case = Instance.new("TextButton")
	case.Name = numero and ("Case" .. numero) or outil.Name
	case.LayoutOrder = ordre or 0
	case.Size = UDim2.fromOffset(CASE, CASE)
	case.Position = numero and UDim2.fromOffset((numero - 1) * (CASE + ECART), 0) or UDim2.new()
	case.BackgroundColor3 = outil and S.CREME or S.CREME_FONCE
	case.BackgroundTransparency = outil and 0 or 0.2
	case.AutoButtonColor = false
	case.Text = ""
	case.Parent = parent
	S.coin(case, 12)
	local enMain = outil ~= nil and tenu(outil)
	S.contour(case, enMain and 4 or 3, enMain and OR or S.CHOCO) -- contour doré = objet en main
	S.reflet(case, 8)
	if numero then
		local n = S.texteContour(case, tostring(numero), 15, 2)
		n.Position = UDim2.fromOffset(5, 2)
		n.Size = UDim2.fromOffset(12, 16)
		n.TextXAlignment = Enum.TextXAlignment.Left
		n.ZIndex = 4
	end
	if not outil then return case end
	if enMain then -- l'objet en main ressort un peu
		local e = Instance.new("UIScale")
		e.Scale = 1.08
		e.Parent = case
	end

	apercu(case, outil)
	local d = S.texteContour(case, detail(outil), 14, 2)
	d.AnchorPoint = Vector2.new(1, 1)
	d.Position = UDim2.new(1, -5, 1, -3)
	d.Size = UDim2.fromOffset(54, 15)
	d.TextXAlignment = Enum.TextXAlignment.Right
	d.ZIndex = 4
	if outil:GetAttribute("Genre") == "pets" and outil:GetAttribute("Equipe") then
		local pastille = Instance.new("Frame") -- pastille verte = pet équipé
		pastille.AnchorPoint = Vector2.new(1, 0)
		pastille.Position = UDim2.new(1, -5, 0, 5)
		pastille.Size = UDim2.fromOffset(14, 14)
		pastille.BackgroundColor3 = S.MENTHE
		pastille.ZIndex = 4
		pastille.Parent = case
		S.coin(pastille, 7)
		S.contour(pastille, 2)
	end

	case.Activated:Connect(function()
		if not vientDeGlisser then basculerMain(outil) end
	end)
	case.InputBegan:Connect(function(entree)
		if entree.UserInputType == Enum.UserInputType.MouseButton1 or entree.UserInputType == Enum.UserInputType.Touch then
			glisse = { outil = outil, source = numero, debut = Vector2.new(entree.Position.X, entree.Position.Y), actif = false }
		end
	end)
	case.MouseEnter:Connect(function()
		local equipe = outil:GetAttribute("Genre") == "pets" and (outil:GetAttribute("Equipe") and " · Equipped" or " · hold + click to equip") or ""
		bulle.Text = outil.Name .. equipe
		bulle.Position = UDim2.fromOffset(case.AbsolutePosition.X + CASE / 2, case.AbsolutePosition.Y - 6)
		bulle.Visible = true
	end)
	case.MouseLeave:Connect(function() bulle.Visible = false end)
	return case
end

---------------------------------------------------------------- remplir

-- La barre : chaque objet garde sa case ; seul un NOUVEL objet prend tout seul la première case libre
local function remplirBarre(possedes)
	parCle = {}
	for _, o in possedes do parCle[cle(o)] = o end
	for k in connus do
		if not parCle[k] then connus[k] = nil end -- vendu / utilisé : on l'oublie
	end
	for i = 1, NB_CASES do
		if barre[i] and not parCle[barre[i]] then barre[i] = nil end
	end
	table.sort(possedes, function(a, b)
		local ga, gb = ORDRE[a:GetAttribute("Genre")] or 9, ORDRE[b:GetAttribute("Genre")] or 9
		if ga ~= gb then return ga < gb end
		return a.Name < b.Name
	end)
	for _, o in possedes do
		local k = cle(o)
		if not connus[k] then
			connus[k] = true
			if not caseDe(k) then
				for i = 1, NB_CASES do
					if not barre[i] then barre[i] = k break end
				end
			end
		end
	end
	for _, c in cadreBarre:GetChildren() do
		if not c:IsA("UIScale") then c:Destroy() end -- garde la réduction téléphone
	end
	for i = 1, NB_CASES do creerCase(cadreBarre, barre[i] and parCle[barre[i]], i) end
end

local function remplirGrille(possedes)
	for _, c in grille:GetChildren() do
		if c:IsA("GuiButton") then c:Destroy() end
	end
	for f, b in boutonsFiltres do
		S.colorer(b, f == filtreActif and S.ROSE or S.GRIS) -- onglet choisi en rose
	end
	local mot = recherche.Text:lower()
	local liste = {}
	for _, o in possedes do
		local genre = o:GetAttribute("Genre")
		-- déjà dans la barre : on ne le montre pas une 2e fois (la barre est remplie juste avant)
		if not caseDe(cle(o)) and (not filtreActif.genres or filtreActif.genres[genre]) and (mot == "" or o.Name:lower():find(mot, 1, true)) then
			table.insert(liste, o)
		end
	end
	table.sort(liste, function(a, b)
		local ga, gb = ORDRE[a:GetAttribute("Genre")] or 9, ORDRE[b:GetAttribute("Genre")] or 9
		if ga ~= gb then return ga < gb end
		local va, vb = a:GetAttribute("Valeur") or 0, b:GetAttribute("Valeur") or 0
		if va ~= vb then return va > vb end -- bonbons les plus précieux d'abord
		return a.Name < b.Name
	end)
	-- shortcut: un aperçu 3D par case ; avec des centaines de bonbons ça peut ramer → paginer si besoin
	for i, o in liste do creerCase(grille, o, nil, i) end
	vide.Visible = #liste == 0
	vide.Text = mot ~= "" and "Nothing matches your search." or "Nothing here yet."
end

local function remplir()
	bulle.Visible = false
	local possedes = objetsPossedes()
	remplirBarre(table.clone(possedes))
	if panneau.Visible then remplirGrille(possedes) end
end

-- plusieurs changements d'un coup = 1 seul rafraîchissement
local aRafraichir = false
local function demanderRafraichir()
	if aRafraichir then return end
	aRafraichir = true
	task.defer(function()
		aRafraichir = false
		remplir()
	end)
end

---------------------------------------------------------------- commandes

local function basculerGrille()
	panneau.Visible = not panneau.Visible
	remplir()
end
ouvrir.Activated:Connect(basculerGrille)
-- grille ouverte : l'inventaire passe devant tous les autres menus (même l'écran d'éclosion, DisplayOrder 10)
panneau:GetPropertyChangedSignal("Visible"):Connect(function()
	gui.DisplayOrder = panneau.Visible and 20 or 0
end)
for f, b in boutonsFiltres do
	b.Face.Activated:Connect(function()
		filtreActif = f
		remplir()
	end)
end
recherche:GetPropertyChangedSignal("Text"):Connect(demanderRafraichir)

local TOUCHES = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five,
	Enum.KeyCode.Six, Enum.KeyCode.Seven, Enum.KeyCode.Eight, Enum.KeyCode.Nine }
UserInputService.InputBegan:Connect(function(entree, dejaUtilise)
	if dejaUtilise or UserInputService:GetFocusedTextBox() then return end -- pas pendant qu'on écrit (chat, recherche)
	-- ² sur un clavier AZERTY = la touche ` d'un clavier QWERTY (même place)
	if entree.KeyCode == Enum.KeyCode.B or entree.KeyCode == Enum.KeyCode.Backquote then
		basculerGrille()
		return
	end
	local i = table.find(TOUCHES, entree.KeyCode)
	if i and barre[i] then basculerMain(parCle[barre[i]]) end
end)

---------------------------------------------------------------- glisser-déposer

local function dedans(objet, pos)
	local a, t = objet.AbsolutePosition, objet.AbsoluteSize
	return pos.X >= a.X and pos.X <= a.X + t.X and pos.Y >= a.Y and pos.Y <= a.Y + t.Y
end

local function deposer(pos)
	local k = cle(glisse.outil)
	for j = 1, NB_CASES do
		local case = cadreBarre:FindFirstChild("Case" .. j)
		if case and dedans(case, pos) then
			local ancienne = caseDe(k)
			if ancienne then barre[ancienne] = barre[j] end -- déjà dans la barre : on échange les 2 cases
			barre[j] = k
			connus[k] = true
			return
		end
	end
	-- d'une case de la barre vers la grille ouverte : on l'enlève de la barre (il reste dans l'inventaire)
	if glisse.source and panneau.Visible and dedans(panneau, pos) then
		barre[glisse.source] = nil
	end
end

UserInputService.InputChanged:Connect(function(entree)
	if not glisse then return end
	if entree.UserInputType ~= Enum.UserInputType.MouseMovement and entree.UserInputType ~= Enum.UserInputType.Touch then return end
	local pos = Vector2.new(entree.Position.X, entree.Position.Y)
	if not glisse.actif and (pos - glisse.debut).Magnitude > 10 then -- on a vraiment bougé : ce n'est plus un clic
		glisse.actif = true
		bulle.Visible = false
		local fantome = Instance.new("Frame")
		fantome.Size = UDim2.fromOffset(CASE, CASE)
		fantome.BackgroundColor3 = S.CREME
		fantome.BackgroundTransparency = 0.2
		fantome.ZIndex = 30
		fantome.Parent = gui
		S.coin(fantome, 12)
		S.contour(fantome, 3, OR)
		apercu(fantome, glisse.outil)
		glisse.fantome = fantome
	end
	if glisse.fantome then
		glisse.fantome.Position = UDim2.fromOffset(pos.X - CASE / 2, pos.Y - CASE / 2)
	end
end)

UserInputService.InputEnded:Connect(function(entree)
	if not glisse then return end
	if entree.UserInputType ~= Enum.UserInputType.MouseButton1 and entree.UserInputType ~= Enum.UserInputType.Touch then return end
	local g = glisse
	glisse = nil
	if not g.actif then return end -- simple clic : Activated s'en occupe
	glisse = g
	deposer(Vector2.new(entree.Position.X, entree.Position.Y))
	glisse = nil
	g.fantome:Destroy()
	vientDeGlisser = true -- le relâchement ne doit pas aussi compter comme un clic
	task.defer(function() vientDeGlisser = false end)
	remplir()
end)

-- Pet tenu en main : un clic l'équipe ou le range (c'est le serveur qui vérifie, 2 max)
local branches = setmetatable({}, { __mode = "k" }) -- pets déjà branchés
local suivis = setmetatable({}, { __mode = "k" })   -- objets dont on suit déjà les attributs
local function brancherPet(outil)
	if branches[outil] or outil:GetAttribute("Genre") ~= "pets" then return end
	branches[outil] = true
	outil.Activated:Connect(function()
		gererPet:FireServer(outil:GetAttribute("Equipe") and "unequip" or "equip", outil:GetAttribute("Id"))
	end)
end

---------------------------------------------------------------- suivre les changements

local function surveiller(conteneur)
	local function nouvel(enfant)
		if enfant:IsA("Tool") then
			brancherPet(enfant)
			if not suivis[enfant] then
				suivis[enfant] = true
				enfant.AttributeChanged:Connect(demanderRafraichir) -- quantité, pet équipé…
			end
		end
		demanderRafraichir()
	end
	conteneur.ChildAdded:Connect(nouvel)
	conteneur.ChildRemoved:Connect(demanderRafraichir)
	for _, enfant in conteneur:GetChildren() do nouvel(enfant) end
end

surveiller(joueur:WaitForChild("Backpack"))
if joueur.Character then surveiller(joueur.Character) end
joueur.CharacterAdded:Connect(function(perso)
	surveiller(perso)
	surveiller(joueur:WaitForChild("Backpack")) -- le sac est recréé à chaque réapparition
end)
remplir()
