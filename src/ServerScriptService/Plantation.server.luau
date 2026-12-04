-- Plantation (SERVEUR)
-- 1) Le joueur tient un sachet et clique sur SON champ : un arbre à barbe à papa est planté.
-- 2) L'arbre grandit, puis porte jusqu'à 3 bonbons. Chaque bonbon cueilli repousse
--    après le temps de sa rareté (DonneesBonbons : pousse).
-- 3) Chaque bonbon est unique : en mûrissant il reçoit sa taille et peut-être des mutations.
--    Le joueur choisit quel bonbon cueillir (un bouton "Harvest" par bonbon).
--    Les bonbons cueillis vont dans l'inventaire (à vendre au stand).
-- Outils branchés ici : Syrup Can et Glitter Fertilizer (sur un arbre), Sugar Sprinkler (posé sur le champ),
-- Candy Spade (outil de base : retire un arbre ; ses bonbons mûrs sont récoltés avant).
-- Passifs des pets branchés ici : pousse, taille, récolte double, mûrissement, Sour Frog,
-- Bubblegum Octopus, Sugar Dragon, Chocolate Turtle (voir EffetsPets).
-- Vol : un autre joueur peut voler un bonbon mûr en payant 99 Robux (Developer Product), sauf s'il est
-- protégé par un Candy Lock (posé par le propriétaire sur un bonbon mûr, jusqu'à sa récolte).
-- Tout est vérifié ici : le client ne fait que viser.

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Economie = require(script.Parent.Economie)
local OutilsChamp = require(script.Parent.OutilsChamp)
local EffetsPets = require(script.Parent.EffetsPets)
local Apparence = require(script.Parent.ApparenceBonbon)
local DonneesBonbons = require(ReplicatedStorage.DonneesBonbons)
local messageJoueur = ReplicatedStorage:WaitForChild("MessageJoueur")
local Modeles = ReplicatedStorage.Modeles

local RAYON_ARBRE = 2.5          -- place prise au sol par un arbre
local TAILLE_BONBON = 1.4        -- taille (studs) d'un bonbon accroché à l'arbre
local TAILLE_AFFICHEE_MAX = 10   -- un bonbon plus gros reste affiché à 10x (sa vraie taille est dans son nom et son prix)
local LARGEUR_MAX = 8            -- au-delà de 8x, un arbre ne s'élargit plus : il grandit en hauteur
local HAUTEUR_BOUTON = 7         -- bonbon plus haut que ça : ses boutons descendent au sol, juste sous lui
local SIROP_REDUCTION = 0.05     -- Syrup Can : le temps restant de l'arbre baisse de 5 %
local PAILLETTES_BONBONS = 9     -- Glitter Fertilizer : pour les 9 prochains bonbons qui mûrissent sur l'arbre...
local PAILLETTES_MULT = 1.5      -- ... chances de mutation × 1.5
local ARROSEUR_DUREE = 5 * 60    -- Sugar Sprinkler : actif 5 minutes
local ARROSEUR_PORTEE = 14       -- ... sur les arbres à moins de 14 studs
local RAYON_ARROSEUR = 1.2
local ROUGE = '<font color="#ff7070">%s</font>'

local planter = Instance.new("RemoteEvent")
planter.Name = "PlanterSachet"
planter.Parent = ReplicatedStorage

-- (nom de l'outil, cible) : cible = un arbre (Syrup Can) ou une position (Sugar Sprinkler)
local utiliserOutil = Instance.new("RemoteEvent")
utiliserOutil.Name = "UtiliserOutil"
utiliserOutil.Parent = ReplicatedStorage

local modelesArbres = {} -- [id] = modèle dans le monde
local avances = {}       -- [id d'arbre] = fraction de seconde gagnée grâce aux pets (pas encore appliquée)
local minuteurs = {}     -- [joueur] = secondes écoulées pour Sour Frog / Sugar Dragon / Bubblegum Octopus
local enCours = {}       -- petit verrou par joueur (anti double-clic)

local function verrouiller(joueur)
	if enCours[joueur] then return false end
	enCours[joueur] = true
	task.delay(0.3, function() enCours[joueur] = nil end)
	return true
end

---------------------------------------------------------------- modèle d'un arbre

-- Fabrique l'arbre d'un bonbon (pivot = pied du tronc).
-- Chaque bonbon a son propre arbre modélisé dans Blender (Modeles.Arbres).
-- PrimaryPart = Tronc, avec les Attachments Accroche1-3 (bonbons) et Panneau (sommet).
local function construireArbre(nom)
	local modeleBlender = Modeles.Arbres:FindFirstChild(nom)
	assert(modeleBlender, "missing tree model: " .. nom)
	local copie = modeleBlender:Clone()
	copie:SetAttribute("EchelleBase", copie:GetScale()) -- le modèle importé n'est pas à l'échelle 1
	return copie
end


local recolterUn -- défini plus bas
local demanderVol, protegerBonbon -- définis plus bas (section vol)
local PRODUIT_VOL = 3739206450 -- id du Developer Product "Steal a candy" (99 Robux, créé le 2026-12-03)
local PRIX_VOL = 99   -- seulement pour l'affichage : le vrai prix est celui du produit sur Roblox

local Skip = require(script.Parent.Skip) -- Skip (Robux) : finir tout de suite la pousse d'un arbre
local demanderSkip -- défini plus bas (section Skip)

-- petit cadenas au-dessus d'un bonbon protégé
local function montrerCadenas(partie)
	local g = Instance.new("BillboardGui")
	g.Name = "Cadenas"
	g.Size = UDim2.fromOffset(28, 28)
	g.StudsOffsetWorldSpace = Vector3.new(0, 1.3, 0)
	g.MaxDistance = 40
	g.AlwaysOnTop = true -- les bonbons sont souvent dans le feuillage
	g.Adornee = partie
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = "🔒"
	t.TextScaled = true
	t.Parent = g
	g.Parent = partie
end

-- info = { t = taille, m = {mutations} } : le bonbon unique qui pend à l'accroche i
local function creerBonbonVisible(arbre, nom, i, info)
	local modele = Modeles.Bonbons:FindFirstChild(nom)
	if not modele then return end
	local copie = modele:Clone()
	copie.Name = "Bonbon" .. i
	local _, taille = copie:GetBoundingBox()
	copie:ScaleTo(copie:GetScale() * TAILLE_BONBON * math.min(info.t, TAILLE_AFFICHEE_MAX) / math.max(taille.X, taille.Y, taille.Z))
	local pieces = {}
	for _, p in copie:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			table.insert(pieces, p)
		end
	end
	Apparence.montrerMutations(pieces, info.m)

	-- on déplace le bonbon pour que son centre tombe sur le point d'accroche
	local centre = copie:GetBoundingBox().Position
	local cible = arbre.PrimaryPart["Accroche" .. i].WorldPosition -- point prévu dans Blender
	copie:PivotTo(copie:GetPivot() + (cible - centre))
	local partie = copie.PrimaryPart or pieces[1]
	local support = partie
	local pied = arbre:GetPivot().Position
	if cible.Y - pied.Y > HAUTEUR_BOUTON then -- trop haut pour le joueur : boutons au sol, sous le bonbon
		support = Instance.new("Attachment")
		support.Name = "BoutonsSol"
		support.Parent = partie -- détruit avec le bonbon
		support.WorldPosition = Vector3.new(cible.X, pied.Y + 3, cible.Z)
	end

	-- un bouton par bonbon : le joueur choisit lequel cueillir en le visant
	local bouton = Instance.new("ProximityPrompt")
	bouton.Name = "Recolter"
	bouton.ActionText = "Harvest"
	bouton.ObjectText = Apparence.nomComplet(nom, info.m) .. string.format(" · %.2fx", info.t)
	bouton.HoldDuration = 0.2
	bouton.MaxActivationDistance = 9
	bouton.RequiresLineOfSight = false
	bouton.Parent = support
	bouton.Triggered:Connect(function(qui)
		recolterUn(qui, arbre, i)
	end)
	-- les autres joueurs : Steal ; le propriétaire : Lock (s'il tient un Candy Lock).
	-- Le LocalScript BoutonsBonbons n'affiche à chacun que les boutons qui le concernent.
	if info.verrou then
		montrerCadenas(partie)
	else
		local voler = Instance.new("ProximityPrompt")
		voler.Name = "Voler"
		voler.ActionText = "Steal (R$" .. PRIX_VOL .. ")"
		voler.ObjectText = bouton.ObjectText
		voler.HoldDuration = 0.5
		voler.MaxActivationDistance = 9
		voler.RequiresLineOfSight = false
		voler.Parent = bouton.Parent
		voler.Triggered:Connect(function(qui) demanderVol(qui, arbre, i) end)
		local proteger = voler:Clone() -- (un clone ne copie pas les connexions)
		proteger.Name = "Proteger"
		proteger.ActionText = "Lock"
		proteger.Enabled = false
		proteger.Parent = bouton.Parent
		proteger.Triggered:Connect(function(qui) protegerBonbon(qui, arbre, i) end)
	end
	copie.Parent = arbre
end

---------------------------------------------------------------- affichage d'un arbre

-- Le bonbon unique de l'accroche i : sa taille et ses mutations sont tirées quand il mûrit
-- (avec les pets équipés à ce moment-là), puis gardées (sauvegardées) jusqu'à la cueillette.
-- Clés en texte ("1", "2", "3") : un tableau à trous ne se sauvegarde pas bien dans le DataStore.
local function infoBonbon(joueur, entree, i, b)
	entree.bonbons = entree.bonbons or {}
	local cle = tostring(i)
	if not entree.bonbons[cle] then
		b = b or EffetsPets.bonus(joueur)
		local bonusMutation = b.mutation
		if (entree.paillettes or 0) > 0 then -- Glitter Fertilizer : ce bonbon en profite, il en reste un de moins
			bonusMutation = (1 + bonusMutation) * PAILLETTES_MULT - 1
			entree.paillettes -= 1
		end
		entree.bonbons[cle] = {
			t = math.round((entree.taille or 1) * DonneesBonbons.tirerFacteurFruit() * (1 + b.taille) * 100) / 100,
			m = DonneesBonbons.tirerMutations(bonusMutation),
		}
	end
	return entree.bonbons[cle]
end

local function etiquette(parent, nomLabel, position, couleur)
	local t = Instance.new("TextLabel")
	t.Name = nomLabel
	t.Size = UDim2.new(1, 0, 0.5, 0)
	t.Position = position
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = couleur
	t.TextStrokeTransparency = 0.3
	t.Parent = parent
	return t
end

-- Étire le tronc de dy studs : tout ce qui est au-dessus (feuillage, bonbons) monte d'autant
local function etirer(modele, dy)
	local tronc = modele.PrimaryPart
	for _, p in modele:GetDescendants() do
		if p:IsA("BasePart") and p ~= tronc and not (p.Name == "Sol" and p.Parent == modele) then
			p.CFrame += Vector3.yAxis * dy
		elseif p:IsA("Attachment") and p.Parent == tronc then
			p.Position += Vector3.yAxis * dy / 2 -- le tronc monte de dy/2 : ses accroches suivent le feuillage
		end
	end
	tronc.Size += Vector3.yAxis * dy
	tronc.CFrame += Vector3.yAxis * dy / 2
end

-- Met à jour la taille de l'arbre, les bonbons visibles, le texte et le bouton
local function rafraichirArbre(entree)
	local modele = modelesArbres[entree.id]
	if not modele then return end
	local maintenant = os.time()
	local pousse = DonneesBonbons.dureePousseArbre(entree.nom, entree.taille)

	-- taille : l'arbre grandit jusqu'à être adulte
	local progression = 1 - math.clamp((entree.adulte - maintenant) / pousse, 0, 1)
	-- largeur : sa taille (max 8x, ou moins s'il manquait de place) ; le reste de sa taille part en hauteur
	local largeur = entree.largeur or 1
	local echelle = (modele:GetAttribute("EchelleBase") or 1) * largeur * (0.35 + 0.65 * progression)
	if math.abs(modele:GetScale() / echelle - 1) > 0.003 then
		etirer(modele, -(modele:GetAttribute("Etirement") or 0)) -- on défait l'étirement avant de changer l'échelle
		modele:ScaleTo(echelle)
		local dy = ((entree.taille or 1) / largeur - 1) * modele.PrimaryPart.Size.Y
		etirer(modele, dy)
		modele:SetAttribute("Etirement", dy)
	end

	local prets, prochain = 0, math.huge
	for i, t in entree.pret do
		local visible = modele:FindFirstChild("Bonbon" .. i)
		if t <= maintenant then
			prets += 1
			if not visible then
				local joueur = Players:GetPlayerByUserId(modele:GetAttribute("Proprietaire"))
				if joueur then creerBonbonVisible(modele, entree.nom, i, infoBonbon(joueur, entree, i)) end
			end
		else
			prochain = math.min(prochain, t)
			if visible then visible:Destroy() end
		end
	end

	local paillettes = entree.paillettes or 0
	-- taille actuelle (elle grandit avec l'arbre), comparée à l'arbre de base adulte (= 1x)
	local tailleActuelle = (entree.taille or 1) * (0.35 + 0.65 * progression)
	modele.Panneau.Titre.Text = entree.nom .. string.format(" %.2fx", tailleActuelle)
		.. (paillettes > 0 and "  ✨" .. paillettes or "")
	local brillance = modele.PrimaryPart:FindFirstChild("Paillettes")
	if paillettes > 0 and not brillance then
		brillance = Instance.new("Sparkles")
		brillance.Name = "Paillettes"
		brillance.SparkleColor = Color3.fromRGB(200, 120, 255)
		brillance.Parent = modele.PrimaryPart
	elseif paillettes == 0 and brillance then
		brillance:Destroy()
	end

	-- bouton Skip (Robux) au pied de l'arbre, seulement pendant la pousse
	local pied = modele.Sol:FindFirstChild("PiedArbre")
	if maintenant < entree.adulte then
		if not pied then
			pied = Instance.new("Attachment")
			pied.Name = "PiedArbre"
			pied.Parent = modele.Sol
			local skip = Instance.new("ProximityPrompt")
			skip.Name = "Passer"
			skip.ObjectText = "Finish growing now"
			skip.HoldDuration = 0.5
			skip.RequiresLineOfSight = false
			skip.MaxActivationDistance = 8 + RAYON_ARBRE * (entree.largeur or 1) -- un tronc large éloigne le joueur du centre
			skip.Parent = pied
			skip.Triggered:Connect(function(qui) demanderSkip(qui, modele) end)
		end
		pied.WorldPosition = modele:GetPivot().Position + Vector3.new(0, 3, 0) -- l'échelle de l'arbre change pendant la pousse
		pied.Passer.ActionText = "Skip (R$" .. Skip.palier(entree.adulte - maintenant).prix .. ")"
	elseif pied then
		pied:Destroy()
	end

	local etat = modele.Panneau.Etat
	if maintenant < entree.adulte then
		etat.Text = "Growing " .. OutilsChamp.texteTemps(entree.adulte - maintenant)
	elseif prets == #entree.pret then
		etat.Text = prets .. "/" .. #entree.pret .. " ready!"
	else
		etat.Text = prets .. "/" .. #entree.pret .. " ready · next " .. OutilsChamp.texteTemps(prochain - maintenant)
	end
	etat.TextColor3 = prets > 0 and Color3.fromRGB(130, 255, 150) or Color3.fromRGB(255, 235, 150)
end

local function entreeDe(joueur, modele)
	local d = Economie.donnees(joueur)
	if not d or not modele or modele:GetAttribute("Proprietaire") ~= joueur.UserId then return nil, d end
	for _, entree in d.arbres do
		if entree.id == modele:GetAttribute("Id") then return entree, d end
	end
	return nil, d
end

-- Fait gagner des secondes à un arbre (sans passer en dessous de "maintenant")
local function avancer(entree, secondes)
	local maintenant = os.time()
	if entree.adulte > maintenant then entree.adulte = math.max(maintenant, entree.adulte - secondes) end
	for j, t in entree.pret do
		if t > maintenant then entree.pret[j] = math.max(maintenant, t - secondes) end
	end
end

-- Cueille le bonbon n° i d'un arbre (il doit être mûr). b = bonus des pets. Renvoie le nombre de bonbons gagnés
local function cueillirUn(joueur, entree, i, b, maintenant)
	local infos = DonneesBonbons.bonbon(entree.nom)
	local info = infoBonbon(joueur, entree, i, b)
	-- plus gros = vaut plus ; chaque mutation multiplie la valeur
	local valeur = infos.prix * DonneesBonbons.REVENTE * info.t * DonneesBonbons.multMutations(info.m)
	if #info.m > 0 then valeur *= 1 + b.valeurMutation end -- Lollipop Owl
	if EffetsPets.estRarePlus(infos.rarete) then valeur *= 1 + b.venteRare end
	if b.murissement > 0 then -- Licorice Snail : +1 % toutes les 2 min passées mûr sur l'arbre (max +8 %)
		local paliers = math.floor((maintenant - entree.pret[i]) / 120)
		valeur *= 1 + math.min(paliers * b.murissement, b.murissement * 8)
	end
	local nb = 1
	Economie.ajouterBonbon(joueur, entree.nom, valeur, info)
	if math.random() < b.doubleRecolte then -- Jelly Slime : parfois 2 bonbons d'un coup
		Economie.ajouterBonbon(joueur, entree.nom, valeur, info)
		nb = 2
	end
	entree.pret[i] = maintenant + DonneesBonbons.rarete(infos.rarete).pousse
	entree.bonbons[tostring(i)] = nil -- le prochain bonbon sera un nouveau bonbon unique
	return nb, info
end

-- Le joueur cueille UN bonbon (celui qu'il a visé)
recolterUn = function(joueur, modele, i)
	local entree = entreeDe(joueur, modele)
	if not entree then
		messageJoueur:FireClient(joueur, ROUGE:format("This isn't your tree!"))
		return
	end
	local maintenant = os.time()
	-- pas de verrou : un bonbon déjà cueilli n'est plus mûr, il ne peut pas être cueilli 2 fois
	if not entree.pret[i] or entree.pret[i] > maintenant then return end
	local nb, info = cueillirUn(joueur, entree, i, EffetsPets.bonus(joueur), maintenant)
	local texte = "<b>" .. Apparence.nomComplet(entree.nom, info.m) .. "</b>" .. string.format(" (%.2fx)", info.t)
	messageJoueur:FireClient(joueur, "Harvested " .. (nb > 1 and "2x " or "") .. texte .. "!")
	rafraichirArbre(entree)
end

---------------------------------------------------------------- vol (Robux) et Candy Lock

local enAttenteVol = {} -- [voleur] = { arbre, i } : le bonbon visé pendant la fenêtre d'achat

-- Le bonbon n° i de cet arbre s'il est mûr : entree, info, propriétaire (sinon nil)
local function bonbonMur(modele, i)
	local proprio = modele and modele.Parent and Players:GetPlayerByUserId(modele:GetAttribute("Proprietaire") or 0)
	local entree = proprio and entreeDe(proprio, modele)
	if not entree or not entree.pret[i] or entree.pret[i] > os.time() then return nil end
	return entree, infoBonbon(proprio, entree, i), proprio
end

-- Fait le vol. false si le bonbon n'est plus volable (cueilli, protégé, propriétaire parti…)
local function volerMaintenant(voleur, cible)
	if not cible then return false end
	local entree, info, proprio = bonbonMur(cible.arbre, cible.i)
	if not entree or info.verrou or proprio == voleur then return false end
	local b = table.clone(EffetsPets.bonus(voleur))
	b.doubleRecolte = 0 -- un vol = 1 seul bonbon
	cueillirUn(voleur, entree, cible.i, b, os.time())
	rafraichirArbre(entree)
	local texte = "<b>" .. Apparence.nomComplet(entree.nom, info.m) .. "</b>"
	messageJoueur:FireClient(voleur, "You stole " .. texte .. " from " .. proprio.DisplayName .. "!")
	messageJoueur:FireClient(proprio, '<font color="#ff7070">' .. voleur.DisplayName .. " stole your " .. texte .. "!</font>")
	task.spawn(Economie.sauvegarderMaintenant, proprio) -- sinon, si le serveur plante, la victime garderait aussi le bonbon
	return true
end

demanderVol = function(voleur, modele, i)
	local entree, info, proprio = bonbonMur(modele, i)
	local d = Economie.donnees(voleur)
	if not entree or not d or proprio == voleur then return end
	if info.verrou then
		messageJoueur:FireClient(voleur, ROUGE:format("This candy is protected by a Candy Lock!"))
		return
	end
	if (d.volsGratuits or 0) > 0 then -- un vol déjà payé mais raté : on l'utilise d'abord
		if volerMaintenant(voleur, { arbre = modele, i = i }) then d.volsGratuits -= 1 end
		return
	end
	if PRODUIT_VOL == 0 then
		messageJoueur:FireClient(voleur, ROUGE:format("Stealing isn't available yet!"))
		return
	end
	enAttenteVol[voleur] = { arbre = modele, i = i }
	MarketplaceService:PromptProductPurchase(voleur, PRODUIT_VOL)
end

---------------------------------------------------------------- Skip (Robux)

-- La pousse de l'arbre est finie tout de suite (ses premiers bonbons sont mûrs)
local function finirPousse(entree)
	local maintenant = os.time()
	entree.adulte = math.min(entree.adulte, maintenant)
	for i, t in entree.pret do entree.pret[i] = math.min(t, maintenant) end
	rafraichirArbre(entree)
end

demanderSkip = function(joueur, modele)
	local entree = entreeDe(joueur, modele)
	if not entree then return end
	Skip.demander(joueur, entree.adulte - os.time(), function()
		local e = entreeDe(joueur, modele) -- l'arbre est-il encore là, et encore en train de pousser ?
		if not e or e.adulte <= os.time() then return false end
		finirPousse(e)
		messageJoueur:FireClient(joueur, "Skipped! Your <b>" .. e.nom .. "</b> is fully grown.")
		return true
	end)
end

-- Roblox appelle ceci quand un achat Robux est payé (et le rappelle tant qu'on ne répond pas "Granted").
-- Attention : un seul ProcessReceipt par jeu ; les futurs produits devront passer par ici.
MarketplaceService.ProcessReceipt = function(recu)
	local palier = Skip.produit(recu.ProductId)
	if recu.ProductId ~= PRODUIT_VOL and not palier then return Enum.ProductPurchaseDecision.NotProcessedYet end
	local voleur = Players:GetPlayerByUserId(recu.PlayerId)
	-- l'achat peut arriver avant que ses données soient chargées : on attend (sauf s'il part)
	while voleur and voleur.Parent and not Economie.donnees(voleur) do task.wait(0.5) end
	local d = voleur and voleur.Parent and Economie.donnees(voleur)
	if not d then return Enum.ProductPurchaseDecision.NotProcessedYet end -- Roblox réessaiera à son retour
	-- shortcut: tous les n° d'achat (vols et Skips) sont gardés dans la sauvegarde ; à nettoyer s'il y en a des milliers
	d.recusVol = d.recusVol or {}
	if not d.recusVol[recu.PurchaseId] then -- jamais 2 fois le même achat
		d.recusVol[recu.PurchaseId] = true
		if palier then
			Skip.paye(voleur, d, palier)
		elseif not volerMaintenant(voleur, enAttenteVol[voleur]) then
			-- le bonbon a disparu pendant le paiement : ses Robux ne sont pas perdus
			d.volsGratuits = (d.volsGratuits or 0) + 1
			messageJoueur:FireClient(voleur, "That candy was already gone, so you got a <b>free steal</b>! Use it on any candy.")
		end
		enAttenteVol[voleur] = nil
	end
	-- on ne confirme à Roblox qu'une fois la sauvegarde écrite
	if Economie.sauvegarderMaintenant(voleur) then return Enum.ProductPurchaseDecision.PurchaseGranted end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

Players.PlayerRemoving:Connect(function(j)
	enAttenteVol[j] = nil
end)

-- Candy Lock : le propriétaire protège un bonbon mûr jusqu'à sa récolte
protegerBonbon = function(joueur, modele, i)
	local entree, info, proprio = bonbonMur(modele, i)
	if not entree or proprio ~= joueur or info.verrou then return end
	if not Economie.retirerUn(joueur, "outils", "Candy Lock") then return end -- il n'en a pas
	info.verrou = true -- sauvegardé avec le bonbon, effacé à la récolte
	local bonbon = modele:FindFirstChild("Bonbon" .. i)
	if bonbon then bonbon:Destroy() end
	rafraichirArbre(entree) -- recrée le bonbon, avec son cadenas et sans bouton Steal
	messageJoueur:FireClient(joueur, "Candy locked! Nobody can steal it until you harvest it.")
end

local function creerArbre(joueur, champ, entree)
	local modele = construireArbre(entree.nom)
	modele.Name = entree.nom
	modele:SetAttribute("Id", entree.id)
	modele:SetAttribute("Proprietaire", joueur.UserId)
	modele:SetAttribute("Rayon", RAYON_ARBRE * (entree.largeur or 1))
	modele:PivotTo(CFrame.new(champ.Sol.Position + Vector3.new(entree.x, champ.Sol.Size.Y / 2, entree.z))
		* CFrame.Angles(0, entree.angle, 0))

	local panneau = Instance.new("BillboardGui")
	panneau.Name = "Panneau"
	panneau.Size = UDim2.fromOffset(170, 44)
	panneau.MaxDistance = 70
	panneau.Adornee = modele.PrimaryPart.Panneau -- Attachment au sommet de l'arbre Blender
	panneau.StudsOffsetWorldSpace = Vector3.new(0, 1.6, 0)
	panneau.Parent = modele
	local rarete = DonneesBonbons.rarete(DonneesBonbons.bonbon(entree.nom).rarete)
	etiquette(panneau, "Titre", UDim2.new(), rarete.couleur).Text = entree.nom
	etiquette(panneau, "Etat", UDim2.fromScale(0, 0.5), Color3.fromRGB(255, 235, 150))

	modelesArbres[entree.id] = modele
	modele.Parent = OutilsChamp.dossier(champ, "Arbres")
	rafraichirArbre(entree)
end

---------------------------------------------------------------- planter un sachet

planter.OnServerEvent:Connect(function(joueur, nom, position)
	if typeof(nom) ~= "string" or typeof(position) ~= "Vector3" then return end
	local infos = DonneesBonbons.bonbon(nom)
	local d = Economie.donnees(joueur)
	if not infos or not d or not verrouiller(joueur) then return end

	local champ, relatif = OutilsChamp.positionSurChamp(joueur, position)
	if not champ then
		messageJoueur:FireClient(joueur, ROUGE:format("Plant it on your own plot!"))
		return
	end
	if #d.arbres >= DonneesBonbons.ARBRES_MAX then
		messageJoueur:FireClient(joueur, ROUGE:format("Your plot is full! (max " .. DonneesBonbons.ARBRES_MAX .. " trees)"))
		return
	end
	if OutilsChamp.tropProche(champ, relatif, RAYON_ARBRE) then
		messageJoueur:FireClient(joueur, ROUGE:format("Too close to something else!"))
		return
	end
	if not Economie.retirerUn(joueur, "packs", nom) then return end -- il n'a pas ce sachet

	-- taille tirée ici (après les vérifications : pas de nouveau tirage en réessayant)
	local taille = DonneesBonbons.tirerTailleArbre()
	-- largeur : jusqu'à 8x, moins s'il n'y a pas la place (bord du champ, voisins) ; il gagne alors en hauteur
	local bord = champ.Sol.Size.X / 2 - math.max(math.abs(relatif.X), math.abs(relatif.Z))
	local largeur = math.min(taille, LARGEUR_MAX)
	while largeur > 1 and (RAYON_ARBRE * largeur > bord or OutilsChamp.tropProche(champ, relatif, RAYON_ARBRE * largeur)) do
		largeur = math.max(1, largeur - 0.25)
	end

	local pousse = DonneesBonbons.dureePousseArbre(nom, taille)
	local adulte = os.time() + pousse
	local pret = {}
	for i = 1, DonneesBonbons.BONBONS_PAR_ARBRE do pret[i] = adulte end
	local entree = {
		id = HttpService:GenerateGUID(false),
		nom = nom,
		x = relatif.X,
		z = relatif.Z,
		angle = math.random() * math.pi * 2,
		adulte = adulte,
		pret = pret,
		taille = taille,
		largeur = largeur,
	}
	table.insert(d.arbres, entree)
	creerArbre(joueur, champ, entree)
	messageJoueur:FireClient(joueur, "Planted <b>" .. nom .. "</b>! First candies in <b>" .. OutilsChamp.texteTemps(pousse) .. "</b>.")
end)

---------------------------------------------------------------- outils

local function creerArroseur(joueur, champ, entree)
	local modele = Modeles.Outils["Sugar Sprinkler"]:Clone()
	modele:SetAttribute("Id", entree.id)
	modele:SetAttribute("Proprietaire", joueur.UserId)
	modele:SetAttribute("Rayon", RAYON_ARROSEUR)
	modele:SetAttribute("Fin", entree.fin)
	modele:PivotTo(CFrame.new(champ.Sol.Position + Vector3.new(entree.x, champ.Sol.Size.Y / 2, entree.z)))

	-- petite pluie de sucre pour montrer qu'il est actif
	local pluie = Instance.new("ParticleEmitter")
	pluie.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pluie.Color = ColorSequence.new(Color3.fromRGB(200, 240, 255))
	pluie.Size = NumberSequence.new(0.25)
	pluie.Rate = 25
	pluie.Lifetime = NumberRange.new(1, 1.6)
	pluie.Speed = NumberRange.new(10, 14)
	pluie.SpreadAngle = Vector2.new(60, 60)
	pluie.Acceleration = Vector3.new(0, -20, 0)
	pluie.Parent = modele.PrimaryPart

	local _, taille = modele:GetBoundingBox()
	local panneau = Instance.new("BillboardGui")
	panneau.Name = "Panneau"
	panneau.Size = UDim2.fromOffset(150, 22)
	panneau.StudsOffsetWorldSpace = Vector3.new(0, taille.Y + 1, 0)
	panneau.MaxDistance = 70
	panneau.Adornee = modele.PrimaryPart
	panneau.Parent = modele
	local etat = etiquette(panneau, "Etat", UDim2.new(), Color3.fromRGB(150, 220, 255))
	etat.Size = UDim2.fromScale(1, 1)
	etat.Text = OutilsChamp.texteTemps(entree.fin - os.time())

	modele.Parent = OutilsChamp.dossier(champ, "Arroseurs")
end

utiliserOutil.OnServerEvent:Connect(function(joueur, nom, cible)
	if typeof(nom) ~= "string" or not verrouiller(joueur) then return end
	local d = Economie.donnees(joueur)
	if not d or (d.outils[nom] or 0) < 1 then return end -- il n'a pas cet outil

	if nom == "Syrup Can" then
		if typeof(cible) ~= "Instance" then return end
		local entree = entreeDe(joueur, cible)
		if not entree then
			messageJoueur:FireClient(joueur, ROUGE:format("Use it on one of your trees!"))
			return
		end
		local racine = joueur.Character and joueur.Character:FindFirstChild("HumanoidRootPart")
		if not racine or (racine.Position - cible:GetPivot().Position).Magnitude > OutilsChamp.DISTANCE_MAX then return end
		local maintenant = os.time()
		local reduire = function(t)
			return t > maintenant and maintenant + math.ceil((t - maintenant) * (1 - SIROP_REDUCTION)) or t
		end
		local utile = entree.adulte > maintenant
		for _, t in entree.pret do utile = utile or t > maintenant end
		if not utile then
			messageJoueur:FireClient(joueur, ROUGE:format("This tree is already full of candies!"))
			return
		end
		if not Economie.retirerUn(joueur, "outils", nom) then return end
		entree.adulte = reduire(entree.adulte)
		for i, t in entree.pret do entree.pret[i] = reduire(t) end
		rafraichirArbre(entree)
		messageJoueur:FireClient(joueur, "Syrup! This tree's remaining growth time was cut by <b>5%</b>.")

	elseif nom == "Sugar Sprinkler" then
		if typeof(cible) ~= "Vector3" then return end
		local champ, relatif = OutilsChamp.positionSurChamp(joueur, cible)
		if not champ then
			messageJoueur:FireClient(joueur, ROUGE:format("Place it on your own plot!"))
			return
		end
		if OutilsChamp.tropProche(champ, relatif, RAYON_ARROSEUR) then
			messageJoueur:FireClient(joueur, ROUGE:format("Too close to something else!"))
			return
		end
		if not Economie.retirerUn(joueur, "outils", nom) then return end
		local entree = { id = HttpService:GenerateGUID(false), x = relatif.X, z = relatif.Z, fin = os.time() + ARROSEUR_DUREE }
		table.insert(d.arroseurs, entree)
		creerArroseur(joueur, champ, entree)
		messageJoueur:FireClient(joueur, "Sprinkler placed! Nearby trees grow <b>2x faster</b> for 5 minutes.")

	elseif nom == "Glitter Fertilizer" then
		if typeof(cible) ~= "Instance" then return end
		local entree = entreeDe(joueur, cible)
		if not entree then
			messageJoueur:FireClient(joueur, ROUGE:format("Use it on one of your trees!"))
			return
		end
		local racine = joueur.Character and joueur.Character:FindFirstChild("HumanoidRootPart")
		if not racine or (racine.Position - cible:GetPivot().Position).Magnitude > OutilsChamp.DISTANCE_MAX then return end
		if not Economie.retirerUn(joueur, "outils", nom) then return end
		entree.paillettes = (entree.paillettes or 0) + PAILLETTES_BONBONS -- s'ajoute si on en remet
		rafraichirArbre(entree)
		messageJoueur:FireClient(joueur, "Glitter! The next <b>" .. entree.paillettes .. " candies</b> of this tree have <b>x1.5</b> mutation chance.")

	elseif nom == "Candy Spade" then -- la confirmation est demandée côté joueur
		if typeof(cible) ~= "Instance" then return end
		local entree = entreeDe(joueur, cible)
		if not entree then
			messageJoueur:FireClient(joueur, ROUGE:format("Use it on one of your trees!"))
			return
		end
		local racine = joueur.Character and joueur.Character:FindFirstChild("HumanoidRootPart")
		if not racine or (racine.Position - cible:GetPivot().Position).Magnitude > OutilsChamp.DISTANCE_MAX then return end
		-- les bonbons mûrs vont d'abord dans l'inventaire : rien n'est perdu
		local maintenant, b, nb = os.time(), EffetsPets.bonus(joueur), 0
		for i, t in entree.pret do
			if t <= maintenant then nb += cueillirUn(joueur, entree, i, b, maintenant) end
		end
		-- shortcut: retrouvé par id ; si l'arbre n'est plus dans la liste, on ne retire RIEN (table.remove(t, nil) enlèverait le dernier arbre)
		local k
		for n, a in d.arbres do if a.id == entree.id then k = n end end
		if not k then return end
		table.remove(d.arbres, k)
		modelesArbres[entree.id] = nil
		avances[entree.id] = nil
		cible:Destroy()
		messageJoueur:FireClient(joueur, "Tree removed!" .. (nb > 0 and " Its <b>" .. nb .. " ripe " .. (nb > 1 and "candies" or "candy") .. "</b> went to your inventory." or ""))
	end
	-- Candy Lock : s'utilise avec le bouton Lock sur un bonbon (voir section vol)
end)

---------------------------------------------------------------- arrivée / départ

Economie.quandCharge(function(joueur)
	local champ
	for _ = 1, 30 do -- le champ est attribué par GestionChamps, on l'attend un peu
		champ = OutilsChamp.champDe(joueur)
		if champ or not joueur.Parent then break end
		task.wait(0.5)
	end
	local d = Economie.donnees(joueur)
	if not champ or not d then return end
	for _, entree in d.arbres do
		creerArbre(joueur, champ, entree)
	end
	for i = #d.arroseurs, 1, -1 do
		if d.arroseurs[i].fin > os.time() then
			creerArroseur(joueur, champ, d.arroseurs[i])
		else
			table.remove(d.arroseurs, i)
		end
	end
end)

Players.PlayerRemoving:Connect(function(joueur)
	local champ = OutilsChamp.champDe(joueur)
	for _, nom in { "Arbres", "Arroseurs" } do
		local dossier = champ and champ:FindFirstChild(nom)
		for _, modele in dossier and dossier:GetChildren() or {} do
			if modele:GetAttribute("Proprietaire") == joueur.UserId then
				modelesArbres[modele:GetAttribute("Id")] = nil
				modele:Destroy()
			end
		end
	end
	enCours[joueur] = nil
	minuteurs[joueur] = nil
end)

---------------------------------------------------------------- chaque seconde

while true do
	local maintenant = os.time()
	for _, joueur in Players:GetPlayers() do
		local d = Economie.donnees(joueur)
		local champ = d and OutilsChamp.champDe(joueur)
		if champ then
			-- arroseurs : les arbres à portée gagnent 1 seconde de plus (= pousse 2x plus vite)
			local dossier = champ:FindFirstChild("Arroseurs")
			for i = #d.arroseurs, 1, -1 do
				local a = d.arroseurs[i]
				local modele
				for _, m in dossier and dossier:GetChildren() or {} do
					if m:GetAttribute("Id") == a.id then modele = m end
				end
				if a.fin <= maintenant then
					table.remove(d.arroseurs, i)
					if modele then modele:Destroy() end
				else
					if modele then modele.Panneau.Etat.Text = OutilsChamp.texteTemps(a.fin - maintenant) end
					for _, arbre in d.arbres do
						if (Vector2.new(arbre.x, arbre.z) - Vector2.new(a.x, a.z)).Magnitude <= ARROSEUR_PORTEE then
							arbre.boost = true
						end
					end
				end
			end
			local b = EffetsPets.bonus(joueur)
			local m = minuteurs[joueur] or { saut = 0, souffle = 0, poulpe = 0 }
			minuteurs[joueur] = m

			-- Sour Frog : toutes les 3 min, un arbre au hasard gagne 1 min
			if b.saut > 0 then
				m.saut += 1
				if m.saut >= 180 and #d.arbres > 0 then
					m.saut = 0
					avancer(d.arbres[math.random(#d.arbres)], math.floor(b.saut))
				end
			end
			-- Sugar Dragon : toutes les 10 min, tous les arbres gagnent 2 min
			if b.souffle > 0 then
				m.souffle += 1
				if m.souffle >= 600 then
					m.souffle = 0
					for _, arbre in d.arbres do avancer(arbre, math.floor(b.souffle)) end
					messageJoueur:FireClient(joueur, "<b>Dragon Breath!</b> All your trees grew faster.")
				end
			end
			-- Bubblegum Octopus : cueille tout seul un bonbon mûr toutes les 20 s
			if b.cueilletteAuto > 0 then
				m.poulpe += 1
				if m.poulpe >= 20 / b.cueilletteAuto then
					m.poulpe = 0
					local fait = false
					for _, arbre in d.arbres do
						for i, t in arbre.pret do
							if not fait and t <= maintenant then
								cueillirUn(joueur, arbre, i, b, maintenant)
								fait = true
							end
						end
					end
				end
			end

			for _, arbre in d.arbres do
				if arbre.boost then -- arroseur : 1 seconde de plus (= 2x plus vite)
					arbre.boost = nil
					avancer(arbre, 1)
				end
				-- pets : pousse plus rapide (les fractions de seconde s'accumulent)
				local rarete = DonneesBonbons.bonbon(arbre.nom).rarete
				local extra = b.croissance + (EffetsPets.estRarePlus(rarete) and b.croissanceRare or 0)
				if extra > 0 then
					local cumul = (avances[arbre.id] or 0) + extra
					local entier = math.floor(cumul)
					avances[arbre.id] = cumul - entier
					if entier > 0 then avancer(arbre, entier) end
				end
				rafraichirArbre(arbre)
			end
		end
	end
	task.wait(1)
end
