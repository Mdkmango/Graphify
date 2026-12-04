-- Economie (SERVEUR uniquement)
-- Gère l'argent (Cash) et les packs possédés par chaque joueur, et les sauvegarde.
-- Le client ne peut jamais modifier ces valeurs : tout passe par ce module.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local formater = require(ReplicatedStorage.FormatNombre)
local Apparence = require(script.Parent.ApparenceBonbon)

local ARGENT_DEPART = 500
local OUTIL_DE_BASE = "Candy Spade" -- donné à tous les joueurs, jamais consommé (retire un arbre, voir Plantation)
local INTERVALLE_SAUVEGARDE = 120 -- secondes

local Economie = {}

local magasin = DataStoreService:GetDataStore("JoueursBonbons_v1")
local donnees = {}  -- [joueur] = { argent = nombre, packs = { [nom] = nombre }, outils = { [nom] = nombre }, pets = { {nom, taille}, ... },
--   oeufs = { [nom] = nombre } (dans l'inventaire), oeufsPoses = { {nom, x, z, fin}, ... } (posés sur le champ),
--   arbres = { {id, nom, x, z, angle, adulte, pret = {t1, t2, t3}}, ... }, arroseurs = { {id, x, z, fin}, ... },
--   bonbons = { {id, nom, t = taille, m = {mutations}, valeur = Cash}, ... } (récoltés, pas encore vendus : chacun est unique),
--   achatsStock = { cycle, noms = { [objet] = true } } (voir ReplicatedStorage.Stock) }
local charge = {}   -- [joueur] = true si on a le droit de sauvegarder
local quandChargeListe = {} -- fonctions à lancer quand les données d'un joueur sont prêtes
local quandPetsListe = {}   -- fonctions à lancer quand les pets d'un joueur changent (équipés, supprimés…)
local HttpService = game:GetService("HttpService")
local DonneesPets = require(ReplicatedStorage.DonneesPets)
local MAX_EQUIPES = DonneesPets.MAX_EQUIPES

-- Affiche l'argent dans le classement en haut à droite (format court : 1.5K, 2M…)
local function afficherArgent(joueur)
	local stats = joueur:FindFirstChild("leaderstats")
	local d = donnees[joueur]
	if stats and d then
		stats.Cash.Value = formater(d.argent)
	end
end

-- Chaque objet possédé = un objet dans la barre du bas
-- genre = "packs" -> "Gumdrop Pack x3" | "outils" -> "Syrup Can x2" | "oeufs" -> "Common Egg x1"
local function trouverOutil(joueur, genre, nom)
	for _, conteneur in { joueur:FindFirstChild("Backpack"), joueur.Character } do
		for _, outil in conteneur and conteneur:GetChildren() or {} do
			if outil:IsA("Tool") and outil:GetAttribute("Genre") == genre and outil:GetAttribute("Nom") == nom then
				return outil
			end
		end
	end
end

-- Met le modèle 3D de l'objet dans la main du joueur (pièce "Handle" + le reste soudé dessus)
-- En main, chaque objet a sa vraie taille (la même que dans le monde) :
-- tailleMax = plus grande dimension en studs (bonbons : comme sur l'arbre) ; facteur = échelle du modèle
-- (pets : leur taille, comme quand ils suivent le joueur) ; mutations = effets d'un bonbon unique
local ECHELLE_EN_MAIN = { packs = 0.7 } -- 0.7 = TAILLE_SACHET du tapis roulant ; œufs et outils : taille du modèle
local function ajouterModele(outil, genre, nom, tailleMax, mutations, facteur)
	local dossier = ({ oeufs = "Oeufs", packs = "Sachets", bonbons = "Bonbons", pets = "Pets" })[genre] or "Outils"
	local modele = ReplicatedStorage.Modeles[dossier]:FindFirstChild(nom)
	if not modele then return false end
	local copie = modele:Clone()
	if tailleMax then
		local _, taille = copie:GetBoundingBox()
		copie:ScaleTo(copie:GetScale() * tailleMax / math.max(taille.X, taille.Y, taille.Z))
	else
		copie:ScaleTo(copie:GetScale() * (facteur or ECHELLE_EN_MAIN[genre] or 1))
	end
	local poignee = copie.PrimaryPart
	local pieces = { poignee }
	for _, p in copie:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = false
			p.Massless = true
			if p ~= poignee then
				table.insert(pieces, p)
				local soudure = Instance.new("WeldConstraint")
				soudure.Part0 = poignee
				soudure.Part1 = p
				soudure.Parent = p
			end
			p.Parent = outil
		end
	end
	poignee.Name = "Handle"
	if mutations then Apparence.montrerMutations(pieces, mutations) end
	-- la main tient l'objet par le haut (anse, col du sac…), objet bien droit, face vers l'avant
	local centre, taille = copie:GetBoundingBox()
	local pointPrise = poignee.CFrame:PointToObjectSpace(centre.Position + Vector3.new(0, taille.Y / 2 - 0.3, 0))
	outil.Grip = CFrame.new(pointPrise)
	return true
end

local function rafraichirOutil(joueur, genre, nom)
	local nb = donnees[joueur][genre][nom] or 0
	local outil = trouverOutil(joueur, genre, nom)
	if nb <= 0 then
		if outil then outil:Destroy() end
		return
	end
	if not outil then
		local sac = joueur:FindFirstChild("Backpack")
		if not sac then return end
		outil = Instance.new("Tool")
		outil.RequiresHandle = ajouterModele(outil, genre, nom)
		outil.CanBeDropped = false
		outil:SetAttribute("Genre", genre)
		outil:SetAttribute("Nom", nom)
		outil.Parent = sac
	end
	outil.Name = nom == OUTIL_DE_BASE and nom or nom .. (genre == "packs" and " Pack x" or " x") .. nb
	outil:SetAttribute("Nombre", nb) -- lu par la fenêtre d'inventaire
end

-- Les objets uniques (chaque bonbon récolté, chaque pet) sont chacun un objet à part dans la barre.
-- On aligne les objets sur la liste : on crée ceux qui manquent, on enlève ceux qui n'y sont plus.
-- decrire(element) -> nom affiché, taille max en main, mutations, attributs, facteur d'échelle
local function synchroniserUniques(joueur, genre, liste, decrire)
	local sac = joueur:FindFirstChild("Backpack")
	if not sac then return end
	local existants = {}
	for _, conteneur in { sac, joueur.Character } do
		for _, outil in conteneur and conteneur:GetChildren() or {} do
			if outil:IsA("Tool") and outil:GetAttribute("Genre") == genre then
				existants[outil:GetAttribute("Id")] = outil
			end
		end
	end
	for _, e in liste do
		local nomAffiche, tailleMax, mutations, attributs, facteur = decrire(e)
		local outil = existants[e.id]
		existants[e.id] = nil -- gardé
		if not outil then
			outil = Instance.new("Tool")
			outil.RequiresHandle = ajouterModele(outil, genre, e.nom, tailleMax, mutations, facteur)
			outil.CanBeDropped = false
			outil:SetAttribute("Genre", genre)
			outil:SetAttribute("Nom", e.nom)
			outil:SetAttribute("Id", e.id)
			outil.Parent = sac
		end
		outil.Name = nomAffiche
		for cle, valeur in attributs do outil:SetAttribute(cle, valeur) end
	end
	for _, outil in existants do outil:Destroy() end -- vendus / plus là
end

local function rafraichirBonbons(joueur)
	synchroniserUniques(joueur, "bonbons", donnees[joueur].bonbons, function(b)
		-- en main : même taille que sur l'arbre (1.4 studs × sa taille, affichée au plus à 10x), avec ses mutations
		return Apparence.nomComplet(b.nom, b.m) .. string.format(" %.2fx", b.t), 1.4 * math.min(b.t, 10), b.m,
			{ Taille = b.t, Mutations = table.concat(b.m, ", "), Valeur = b.valeur }
	end)
end

local function rafraichirOutilsPets(joueur)
	synchroniserUniques(joueur, "pets", donnees[joueur].pets, function(pet)
		local poids = DonneesPets.pet(pet.nom).poids * pet.taille ^ 3
		return pet.nom .. string.format(" %.2f kg", poids), nil, nil,
			{ Taille = pet.taille, Poids = poids, Equipe = pet.equipe == true }, pet.taille
	end)
end

local function rafraichirTousLesOutils(joueur)
	for _, genre in { "packs", "outils", "oeufs" } do
		for nom in donnees[joueur][genre] do
			rafraichirOutil(joueur, genre, nom)
		end
	end
	rafraichirBonbons(joueur)
	rafraichirOutilsPets(joueur)
end

-- Anciennes sauvegardes : bonbons = { [nom] = {n, valeur} } -> n bonbons normaux (taille 1, sans mutation)
local function convertirAnciensBonbons(bonbons)
	if next(bonbons) == nil or #bonbons > 0 then return bonbons end
	local liste = {}
	for nom, e in bonbons do
		for _ = 1, e.n do
			table.insert(liste, { id = HttpService:GenerateGUID(false), nom = nom, t = 1, m = {}, valeur = e.valeur / e.n })
		end
	end
	return liste
end

-- Les pets sont des objets dans la barre (attributs Taille, Poids, Equipe) ; un clic en le tenant l'équipe
local function rafraichirPets(joueur)
	if not donnees[joueur] then return end
	rafraichirOutilsPets(joueur)
	for _, fonction in quandPetsListe do
		task.spawn(fonction, joueur)
	end
end

local sauvegardesEnCours = 0 -- attendues à la fermeture du serveur

local function sauvegarder(joueur)
	if not charge[joueur] then return false end -- données jamais chargées : surtout ne rien écraser
	local d = donnees[joueur]
	local ok, err
	sauvegardesEnCours += 1
	for essai = 1, 3 do -- une sauvegarde ratée est retentée (sinon le joueur perd tout depuis la dernière)
		ok, err = pcall(function()
			magasin:SetAsync(tostring(joueur.UserId), d)
		end)
		if ok then break end
		task.wait(essai)
	end
	sauvegardesEnCours -= 1
	if not ok then
		warn("Sauvegarde ratée pour " .. joueur.Name .. " : " .. tostring(err))
	end
	return ok
end

local function charger(joueur)
	local resultat, ok, err
	for essai = 1, 3 do
		ok, err = pcall(function()
			resultat = magasin:GetAsync(tostring(joueur.UserId))
		end)
		if ok then break end
		task.wait(2)
	end
	if not joueur.Parent then return end -- parti pendant le chargement

	if ok then
		donnees[joueur] = {
			argent = resultat and resultat.argent or ARGENT_DEPART,
			packs = resultat and resultat.packs or {},
			outils = resultat and resultat.outils or {},
			pets = resultat and resultat.pets or {},
			oeufs = resultat and resultat.oeufs or {},
			oeufsPoses = resultat and resultat.oeufsPoses or {},
			arbres = resultat and resultat.arbres or {},
			arroseurs = resultat and resultat.arroseurs or {},
			bonbons = convertirAnciensBonbons(resultat and resultat.bonbons or {}),
			achatsStock = resultat and resultat.achatsStock, -- achats du stock des boutiques (voir Stock)
			volsGratuits = resultat and resultat.volsGratuits, -- vols payés mais ratés (voir Plantation)
			recusVol = resultat and resultat.recusVol,         -- n° des achats Robux déjà traités
		}
		charge[joueur] = true
	elseif RunService:IsStudio() then
		-- En test dans Studio sans accès aux DataStores : on joue quand même, sans sauvegarde
		warn("DataStore indisponible dans Studio (" .. tostring(err) .. ") : partie de test, rien ne sera sauvegardé.")
		donnees[joueur] = { argent = ARGENT_DEPART, packs = {}, outils = {}, pets = {}, oeufs = {}, oeufsPoses = {}, arbres = {}, arroseurs = {}, bonbons = {} }
	else
		-- En vrai jeu : mieux vaut refuser que risquer d'écraser la sauvegarde du joueur
		joueur:Kick("We couldn't load your data. Please rejoin!")
		return
	end

	donnees[joueur].outils[OUTIL_DE_BASE] = 1

	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local coins = Instance.new("StringValue")
	coins.Name = "Cash"
	coins.Parent = stats
	stats.Parent = joueur
	afficherArgent(joueur)

	for _, pet in donnees[joueur].pets do
		pet.id = pet.id or HttpService:GenerateGUID(false) -- avant les objets : chaque pet a besoin de son id
	end
	rafraichirTousLesOutils(joueur)
	rafraichirPets(joueur)
	joueur.CharacterAdded:Connect(function()
		joueur:WaitForChild("Backpack")
		rafraichirTousLesOutils(joueur) -- le sac est vidé à chaque réapparition
	end)

	for _, fonction in quandChargeListe do
		task.spawn(fonction, joueur)
	end
end

---------------------------------------------------------------- fonctions publiques

-- Sauvegarde tout de suite (après un achat en Robux). Renvoie true si c'est écrit.
function Economie.sauvegarderMaintenant(joueur)
	return sauvegarder(joueur)
end

function Economie.argent(joueur)
	local d = donnees[joueur]
	return d and d.argent or 0
end

-- Retire de l'argent si le joueur en a assez. Renvoie true si c'est payé.
function Economie.payer(joueur, montant)
	local d = donnees[joueur]
	if not d or montant < 0 or d.argent < montant then
		return false
	end
	d.argent -= montant
	afficherArgent(joueur)
	return true
end

function Economie.ajouterArgent(joueur, montant)
	local d = donnees[joueur]
	if not d or montant < 0 then return end
	d.argent += montant
	afficherArgent(joueur)
end

function Economie.ajouterPack(joueur, nom, nb)
	local d = donnees[joueur]
	if not d then return end
	d.packs[nom] = (d.packs[nom] or 0) + (nb or 1)
	rafraichirOutil(joueur, "packs", nom)
end

-- Ajoute un pet sorti d'un œuf. taille = facteur de taille tiré à l'ouverture (1 = normal)
function Economie.ajouterPet(joueur, nom, taille)
	local d = donnees[joueur]
	if not d then return false end
	table.insert(d.pets, { id = HttpService:GenerateGUID(false), nom = nom, taille = taille, equipe = false })
	rafraichirPets(joueur)
	return true
end

local function petParId(d, id)
	for i, pet in d.pets do
		if pet.id == id then return pet, i end
	end
end

-- Équipe ou range un pet. Renvoie (true) ou (false, message pour le joueur)
function Economie.equiperPet(joueur, id, equiper)
	local d = donnees[joueur]
	local pet = d and petParId(d, id)
	if not pet then return false end
	if equiper and not pet.equipe then
		local nb = 0
		for _, p in d.pets do
			if p.equipe then nb += 1 end
		end
		if nb >= MAX_EQUIPES then
			return false, "You can only equip " .. MAX_EQUIPES .. " pets!"
		end
	end
	pet.equipe = equiper
	rafraichirPets(joueur)
	return true
end

-- Lance fonction(joueur) quand les pets d'un joueur changent
function Economie.quandPetsChangent(fonction)
	table.insert(quandPetsListe, fonction)
end

function Economie.pets(joueur)
	local d = donnees[joueur]
	return d and d.pets or {}
end

function Economie.ajouterOeuf(joueur, nom, nb)
	local d = donnees[joueur]
	if not d then return end
	d.oeufs[nom] = (d.oeufs[nom] or 0) + (nb or 1)
	rafraichirOutil(joueur, "oeufs", nom)
end

-- Retire 1 objet de l'inventaire (genre = "packs", "outils" ou "oeufs"). Renvoie true si c'est fait.
function Economie.retirerUn(joueur, genre, nom)
	local d = donnees[joueur]
	if not d or (d[genre][nom] or 0) < 1 then return false end
	d[genre][nom] -= 1
	if d[genre][nom] == 0 then d[genre][nom] = nil end
	rafraichirOutil(joueur, genre, nom)
	return true
end

-- Accès direct aux données (pour les œufs posés). nil si pas encore chargées.
function Economie.donnees(joueur)
	return donnees[joueur]
end

-- Lance fonction(joueur) dès que les données d'un joueur sont chargées (et pour ceux déjà prêts)
function Economie.quandCharge(fonction)
	table.insert(quandChargeListe, fonction)
	for joueur in donnees do
		task.spawn(fonction, joueur)
	end
end

-- Ajoute un bonbon cueilli, unique : info = { t = taille, m = {mutations} }, valeur = ce qu'il rapportera à la vente
function Economie.ajouterBonbon(joueur, nom, valeur, info)
	local d = donnees[joueur]
	if not d then return end
	table.insert(d.bonbons, { id = HttpService:GenerateGUID(false), nom = nom, t = info.t, m = table.clone(info.m), valeur = valeur })
	rafraichirBonbons(joueur)
end

-- Vend des bonbons ou des pets (genre = "bonbons" ou "pets") : ceux pour qui choisir(e) est vrai.
-- prix(e) = Cash rapporté par cet objet. Renvoie (Cash gagné, nombre vendus)
function Economie.vendre(joueur, genre, choisir, prix)
	local d = donnees[joueur]
	if not d or (genre ~= "bonbons" and genre ~= "pets") then return 0, 0 end
	local liste, total, nb = d[genre], 0, 0
	for i = #liste, 1, -1 do -- à l'envers : on peut retirer sans sauter d'élément
		if choisir(liste[i]) then
			total += prix(liste[i])
			nb += 1
			table.remove(liste, i)
		end
	end
	if nb == 0 then return 0, 0 end
	if genre == "pets" then rafraichirPets(joueur) else rafraichirBonbons(joueur) end -- pets : enlève aussi ceux qui suivaient
	total = math.floor(total)
	d.argent += total
	afficherArgent(joueur)
	return total, nb
end

function Economie.ajouterOutil(joueur, nom, nb)
	local d = donnees[joueur]
	if not d then return end
	d.outils[nom] = (d.outils[nom] or 0) + (nb or 1)
	rafraichirOutil(joueur, "outils", nom)
end

---------------------------------------------------------------- démarrage

Players.PlayerAdded:Connect(charger)
for _, joueur in Players:GetPlayers() do
	task.spawn(charger, joueur)
end

Players.PlayerRemoving:Connect(function(joueur)
	sauvegarder(joueur)
	donnees[joueur] = nil
	charge[joueur] = nil
end)

-- Fermeture du serveur : on sauvegarde tout le monde en parallèle
game:BindToClose(function()
	local restants = 0
	for _, joueur in Players:GetPlayers() do
		restants += 1
		task.spawn(function()
			sauvegarder(joueur)
			restants -= 1
		end)
	end
	-- on attend aussi les sauvegardes déjà lancées par PlayerRemoving (le dernier joueur parti),
	-- sans dépasser les 30 s que Roblox laisse avant de fermer
	local debut = os.clock()
	while (restants > 0 or sauvegardesEnCours > 0) and os.clock() - debut < 25 do task.wait() end
end)

-- Sauvegarde régulière, au cas où le serveur planterait
task.spawn(function()
	while true do
		task.wait(INTERVALLE_SAUVEGARDE)
		for _, joueur in Players:GetPlayers() do
			task.spawn(sauvegarder, joueur)
		end
	end
end)

return Economie
