-- PlacementObjets (côté joueur)
-- Quand le joueur tient un œuf, un sachet ou un Sugar Sprinkler : un "fantôme" suit la souris.
-- Vert = on peut le poser ici (sur son champ), rouge = non. Clic = demande au serveur.
-- Quand il tient un Syrup Can, un Glitter Fertilizer ou la Candy Spade : il clique sur un de ses arbres
-- (la Candy Spade demande une confirmation avant de retirer l'arbre).
-- Le serveur revérifie tout : ce script ne sert qu'à viser.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local joueur = Players.LocalPlayer
local souris = joueur:GetMouse()
local Modeles = ReplicatedStorage:WaitForChild("Modeles")
local champs = workspace:WaitForChild("Champs")
local placerOeuf = ReplicatedStorage:WaitForChild("PlacerOeuf")
local planterSachet = ReplicatedStorage:WaitForChild("PlanterSachet")
local utiliserOutil = ReplicatedStorage:WaitForChild("UtiliserOutil")

local MARGE_BORD = 2.5 -- même valeur que sur le serveur
local S = require(ReplicatedStorage:WaitForChild("StyleUI"))

-- fenêtre "SURE?" avant de retirer un arbre
local guiConfirmation = Instance.new("ScreenGui")
guiConfirmation.Name = "ConfirmationArbre"
guiConfirmation.ResetOnSpawn = false
guiConfirmation.DisplayOrder = 5
guiConfirmation.Parent = joueur:WaitForChild("PlayerGui")
local demander = S.confirmation(guiConfirmation, "Remove")

-- Ce que fait chaque objet tenu en main
local function regle(outil)
	local genre, nom = outil:GetAttribute("Genre"), outil:GetAttribute("Nom")
	if genre == "oeufs" then
		return { modele = Modeles.Oeufs:FindFirstChild(nom), aide = "Click on your plot to place the egg",
			envoyer = function(pos) placerOeuf:FireServer(nom, pos) end }
	elseif genre == "packs" then
		return { modele = Modeles.Sachets:FindFirstChild(nom), aide = "Click on your plot to plant it",
			envoyer = function(pos) planterSachet:FireServer(nom, pos) end }
	elseif nom == "Sugar Sprinkler" then
		return { modele = Modeles.Outils:FindFirstChild(nom), aide = "Click on your plot to place the sprinkler",
			envoyer = function(pos) utiliserOutil:FireServer(nom, pos) end }
	elseif nom == "Syrup Can" or nom == "Glitter Fertilizer" then
		return { surArbre = true, aide = "Click on one of your trees",
			envoyer = function(arbre) utiliserOutil:FireServer(nom, arbre) end }
	elseif nom == "Candy Spade" then
		return { surArbre = true, aide = "Click on one of your trees to remove it",
			envoyer = function(arbre)
				demander("Remove this <b>" .. arbre.Name .. "</b> tree?\nIts ripe candies go to your inventory.", function()
					utiliserOutil:FireServer(nom, arbre)
				end)
			end }
	end
	return nil -- Candy Lock : pas encore utilisable (attend le vol)
end

local outilTenu, regleTenue, fantome, decalage, surbrillance, cible, valide
local connexion

-- petite aide au-dessus de la barre d'objets (pastille chocolat, comme les notifications)
local gui = Instance.new("ScreenGui")
gui.Name = "AidePlacement"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = joueur:WaitForChild("PlayerGui")
local aide = S.texte(gui, "", 20, S.BLANC)
aide.AnchorPoint = Vector2.new(0.5, 1)
aide.Position = UDim2.new(0.5, 0, 1, -96)
aide.Size = UDim2.fromOffset(0, 36)
aide.AutomaticSize = Enum.AutomaticSize.X
aide.BackgroundColor3 = S.CHOCO
aide.BackgroundTransparency = 0.08
S.coin(aide, 18)
S.contour(aide, 3, S.CARAMEL)
local marge = Instance.new("UIPadding")
marge.PaddingLeft = UDim.new(0, 16)
marge.PaddingRight = UDim.new(0, 16)
marge.Parent = aide

local function monChamp()
	for _, champ in champs:GetChildren() do
		if champ:GetAttribute("Proprietaire") == joueur.UserId then return champ end
	end
end

local function arreter()
	if connexion then connexion:Disconnect() connexion = nil end
	if fantome then fantome:Destroy() fantome = nil end
	if surbrillance then surbrillance:Destroy() surbrillance = nil end
	outilTenu, regleTenue, cible = nil, nil, nil
	gui.Enabled = false
end

local function commencer(outil, r)
	arreter()
	outilTenu, regleTenue = outil, r
	aide.Text = r.aide
	gui.Enabled = true
	surbrillance = Instance.new("Highlight")
	surbrillance.FillTransparency = 0.6
	surbrillance.OutlineTransparency = 0.2

	if r.modele then
		fantome = r.modele:Clone()
		for _, p in fantome:GetDescendants() do
			if p:IsA("BasePart") then
				p.Transparency = math.max(p.Transparency, 0.45)
				p.CanQuery = false
				p.CanCollide = false
				p.Anchored = true
			elseif p:IsA("ParticleEmitter") or p:IsA("BillboardGui") or p:IsA("SurfaceGui") then
				p.Enabled = false
			end
		end
		local boite, taille = fantome:GetBoundingBox()
		decalage = fantome:GetPivot().Position.Y - (boite.Position.Y - taille.Y / 2) -- pour poser le bas au sol
		surbrillance.Parent = fantome
		fantome.Parent = workspace
	else
		surbrillance.Parent = workspace
	end

	local parametres = RaycastParams.new()
	parametres.FilterType = Enum.RaycastFilterType.Exclude
	connexion = RunService.RenderStepped:Connect(function()
		parametres.FilterDescendantsInstances = { joueur.Character, fantome }
		local rayon = souris.UnitRay
		local touche = workspace:Raycast(rayon.Origin, rayon.Direction * 300, parametres)
		local champ = monChamp()
		valide, cible = false, nil
		if r.surArbre then
			-- on cherche l'arbre (à soi) sous la souris
			local arbres = champ and champ:FindFirstChild("Arbres")
			local objet = touche and touche.Instance
			while objet and arbres and objet.Parent ~= arbres do objet = objet.Parent end
			if objet and arbres then
				cible, valide = objet, true
			end
			surbrillance.Adornee = cible
		elseif touche then
			cible = touche.Position
			if champ and touche.Instance == champ.Sol then
				local relatif = touche.Position - champ.Sol.Position
				local demi = champ.Sol.Size.X / 2 - MARGE_BORD
				valide = math.abs(relatif.X) <= demi and math.abs(relatif.Z) <= demi
			end
			fantome:PivotTo(CFrame.new(cible + Vector3.new(0, decalage, 0)))
		end
		local couleur = valide and Color3.fromRGB(90, 230, 120) or Color3.fromRGB(255, 80, 80)
		surbrillance.FillColor = couleur
		surbrillance.OutlineColor = couleur
	end)
end

local branches = setmetatable({}, { __mode = "k" }) -- outils dont le clic est déjà écouté

-- On suit l'objet que le joueur a en main
local function surPersonnage(perso)
	arreter()
	perso.ChildAdded:Connect(function(objet)
		if not objet:IsA("Tool") then return end
		local r = regle(objet)
		if not r then return end
		commencer(objet, r)
		if branches[objet] then return end -- déjà branché lors d'une prise en main précédente
		branches[objet] = true
		objet.Activated:Connect(function()
			if outilTenu == objet and valide and cible then
				regleTenue.envoyer(cible)
			end
		end)
	end)
	perso.ChildRemoved:Connect(function(objet)
		if objet == outilTenu then arreter() end
	end)
end

if joueur.Character then surPersonnage(joueur.Character) end
joueur.CharacterAdded:Connect(surPersonnage)
