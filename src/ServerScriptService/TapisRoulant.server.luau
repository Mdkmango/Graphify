-- TapisRoulant
-- Fait apparaître des sachets de bonbons dans l'usine, les fait glisser
-- jusqu'au bout du tapis, puis les supprime.
-- Tourne sur le SERVEUR : tous les joueurs voient les mêmes sachets.

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Donnees = require(ReplicatedStorage.DonneesBonbons)
local formater = require(ReplicatedStorage.FormatNombre)
local Economie = require(game:GetService("ServerScriptService").Economie)
local EffetsPets = require(game:GetService("ServerScriptService").EffetsPets)
local modelesSachets = ReplicatedStorage.Modeles.Sachets

local modele = workspace:WaitForChild("TapisRoulant")
local tapis = modele:WaitForChild("Tapis")
local dossierSachets = modele:WaitForChild("Sachets")

-- Sortie de l'usine, calculée ici car le serveur voit toute la carte (les joueurs la chargent petit à petit) :
-- AnimationSachets n'affiche la carte d'un sachet qu'une fois cette sortie passée.
local usine = workspace:FindFirstChild("Usine")
if usine then
	local centre, taille = usine:GetBoundingBox()
	modele:SetAttribute("SortieUsine", centre.Position.X + taille.X / 2)
end

local VITESSE = 8        -- studs par seconde
local INTERVALLE = 2.5   -- secondes entre deux sachets
local TAILLE_SACHET = 0.7 -- taille des sachets sur le tapis (1 = taille du modèle)
local RARETES_ANNONCEES = { Mythic = true, Radiant = true }
local ROTATION_SACHET = CFrame.Angles(0, math.rad(90), 0) -- sachets tournés d'un quart de tour sur le tapis

-- Canal pour prévenir les joueurs : le script client AnnoncesSachets affiche le message
local annonce = Instance.new("RemoteEvent")
annonce.Name = "AnnonceSachet"
annonce.Parent = ReplicatedStorage

-- Canal pour un message à UN seul joueur ("You bought…", "Not enough Cash!")
local messageJoueur = Instance.new("RemoteEvent")
messageJoueur.Name = "MessageJoueur"
messageJoueur.Parent = ReplicatedStorage

local DISTANCE_ACHAT = 12 -- studs

-- Ajoute le bouton "Buy" sur un pack. Tout est vérifié ici, sur le serveur.
local function rendreAchetable(sachet, bonbon)
	local bouton = Instance.new("ProximityPrompt")
	bouton.ActionText = "Buy (" .. formater(bonbon.prix) .. " Cash)"
	bouton.ObjectText = bonbon.nom .. " Pack"
	bouton.HoldDuration = 0.4 -- un court appui, pour ne pas acheter par erreur
	bouton.MaxActivationDistance = DISTANCE_ACHAT
	bouton.RequiresLineOfSight = false
	bouton.Parent = sachet.PrimaryPart

	bouton.Triggered:Connect(function(joueur)
		-- 1 achat par joueur : le sachet reste sur le tapis pour les autres (il disparaît chez l'acheteur, voir AnimationSachets)
		local cle = "Achete_" .. joueur.UserId
		if sachet:GetAttribute(cle) or not sachet.Parent then return end
		-- le joueur doit vraiment être à côté (marge car le pack avance)
		local perso = joueur.Character
		local racine = perso and perso:FindFirstChild("HumanoidRootPart")
		if not racine or (racine.Position - sachet.PrimaryPart.Position).Magnitude > DISTANCE_ACHAT + 6 then
			return
		end
		-- pets : Candy Raccoon (-10 %, parfois un pack gratuit), Aurora Unicorn (le pack peut monter d'une rareté)
		local b = EffetsPets.bonus(joueur)
		local prix = math.floor(bonbon.prix * (1 - b.reductionTapis))
		sachet:SetAttribute(cle, true) -- marqué avant de payer : impossible de l'acheter deux fois en cliquant très vite
		if Economie.payer(joueur, prix) then
			local recu = bonbon
			if math.random() < b.amelioration then
				-- un bonbon au hasard de la rareté juste au-dessus (s'il y en a une)
				local rang
				for i, r in Donnees.Raretes do
					if r.nom == bonbon.rarete then rang = i end
				end
				local suivante = rang and Donnees.Raretes[rang + 1]
				local choix = {}
				for _, autre in Donnees.Bonbons do
					if suivante and autre.rarete == suivante.nom then table.insert(choix, autre) end
				end
				if #choix > 0 then recu = choix[math.random(#choix)] end
			end
			Economie.ajouterPack(joueur, recu.nom, 1)
			local message = "You bought a <b>" .. recu.nom .. " Pack</b>!"
			if recu ~= bonbon then message ..= " <b>Aurora Blessing</b> upgraded it!" end
			if prix < bonbon.prix then message ..= " (" .. formater(prix) .. " Cash with your Raccoon)" end
			if math.random() < b.packGratuit then
				Economie.ajouterPack(joueur, recu.nom, 1)
				message ..= " <b>Pack Rat</b>: free extra pack!"
			end
			messageJoueur:FireClient(joueur, message)
		else
			sachet:SetAttribute(cle, nil)
			messageJoueur:FireClient(joueur, '<font color="#ff7070">Not enough Cash!</font>')
		end
	end)
end

-- Vérification : les chances doivent faire 100 au total
local total = 0
for _, b in Donnees.Bonbons do
	total += b.chance
end
assert(math.abs(total - 100) < 0.001, "Les chances des bonbons doivent faire 100 (total actuel : " .. total .. ")")

-- Tire un bonbon au hasard en respectant les chances
local function tirerBonbon()
	local tirage = math.random() * total
	for _, b in Donnees.Bonbons do
		tirage -= b.chance
		if tirage <= 0 then
			return b
		end
	end
	return Donnees.Bonbons[1]
end

-- Soude toutes les pièces au corps du sachet : on ne déplace que le corps, le reste suit
local function souderSachet(sachet)
	local corps = sachet.PrimaryPart
	for _, p in sachet:GetDescendants() do
		if p:IsA("BasePart") and p ~= corps then
			p.Anchored = false
			p.CanCollide = false
			local soudure = Instance.new("WeldConstraint")
			soudure.Part0 = corps
			soudure.Part1 = p
			soudure.Parent = p
		end
	end
	corps.Anchored = true
	corps.CanCollide = false
end

-- Ancre invisible : c'est elle que le serveur fait avancer (et qui porte le bouton "Buy").
-- Le sachet visible y est accroché par la soudure "Flottement", que chaque joueur anime
-- chez lui (lévitation + rotation, voir AnimationSachets) : rien de plus à envoyer sur le réseau.
local function ajouterAncre(sachet)
	local corps = sachet.PrimaryPart
	local ancre = Instance.new("Part")
	ancre.Name = "Ancre"
	ancre.Size = Vector3.one
	ancre.Transparency = 1
	ancre.Anchored = true
	ancre.CanCollide = false
	ancre.CanTouch = false
	ancre.CFrame = corps.CFrame
	ancre.Parent = sachet
	corps.Anchored = false
	local soudure = Instance.new("Weld")
	soudure.Name = "Flottement"
	soudure.Part0 = ancre
	soudure.Part1 = corps
	soudure.Parent = ancre
	sachet.PrimaryPart = ancre
end

-- Départ dans l'usine, arrivée au bout du tapis, sachet posé sur la bande
local demiLongueur = tapis.Size.X / 2
local dessusTapis = tapis.Position.Y + tapis.Size.Y / 2
local depart = Vector3.new(tapis.Position.X - demiLongueur, dessusTapis, tapis.Position.Z)
local arrivee = Vector3.new(tapis.Position.X + demiLongueur, dessusTapis, tapis.Position.Z)
local duree = (arrivee - depart).Magnitude / VITESSE

-- La bande emporte aussi les joueurs qui marchent dessus, à la même vitesse que les packs
tapis.AssemblyLinearVelocity = (arrivee - depart).Unit * VITESSE

while true do
	local bonbon = tirerBonbon()
	local sachet = modelesSachets[bonbon.nom]:Clone()
	sachet:ScaleTo(sachet:GetScale() * TAILLE_SACHET)
	souderSachet(sachet)
	ajouterAncre(sachet)
	rendreAchetable(sachet, bonbon)
	-- hauteur du corps au-dessus du bas du sachet, pour le poser pile sur la bande
	local boite, taille = sachet:GetBoundingBox()
	local leve = Vector3.new(0, sachet.PrimaryPart.Position.Y - (boite.Position.Y - taille.Y / 2), 0)
	sachet:PivotTo(CFrame.new(depart + leve) * ROTATION_SACHET)
	sachet.Parent = dossierSachets

	local mouvement = TweenService:Create(
		sachet.PrimaryPart,
		TweenInfo.new(duree, Enum.EasingStyle.Linear),
		{ CFrame = CFrame.new(arrivee + leve) * ROTATION_SACHET }
	)
	mouvement.Completed:Connect(function()
		sachet:Destroy()
	end)
	mouvement:Play()

	if RARETES_ANNONCEES[bonbon.rarete] then
		annonce:FireAllClients(bonbon.nom, bonbon.rarete)
	end

	task.wait(INTERVALLE)
end
