-- Stock : quels objets des boutiques sont disponibles en ce moment (partagé serveur + joueurs).
-- Toutes les 5 min, le SERVEUR refait un tirage. Il dépend de l'heure : tous les serveurs changent
-- de stock au même moment et ont les mêmes objets (changer de serveur ne sert à rien).
-- (chances : champ "chance" dans DonneesOutils et DonneesPets).
-- Chaque joueur peut acheter chaque objet 1 seule fois par tirage : ses achats vont dans sa sauvegarde
-- (champ achatsStock = { cycle = n° du tirage, noms = { [objet] = true } }), donc valent sur tous les serveurs.
-- Les infos sont posées par le serveur (donc fiables) :
--   attributs de ce module : <objet> = true s'il est en stock, "Cycle" = n° du tirage, "Prochain" = heure du prochain
--   attributs du joueur : "Achete<objet>" = true s'il l'a déjà acheté pendant ce tirage

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Outils = require(ReplicatedStorage:WaitForChild("DonneesOutils"))
local DonneesPets = require(ReplicatedStorage:WaitForChild("DonneesPets"))

local Stock = {}
Stock.DUREE = 5 * 60

local objets = {}
for _, o in Outils do table.insert(objets, o) end
for _, o in DonneesPets.Oeufs do table.insert(objets, o) end
for _, o in objets do
	assert(type(o.chance) == "number" and o.chance >= 0 and o.chance <= 100, o.nom .. " : chance invalide")
end

-- nom d'attribut sans espaces ("Sugar Sprinkler" -> "SugarSprinkler")
local function cle(nom)
	return (nom:gsub("%W", ""))
end

-- "dispo", "achete" ou "epuise"
function Stock.etat(joueur, nom)
	if not script:GetAttribute(cle(nom)) then return "epuise" end
	if joueur:GetAttribute("Achete" .. cle(nom)) then return "achete" end
	return "dispo"
end

-- temps avant le prochain tirage, ex. "4:07"
function Stock.minuteur()
	local reste = math.max(0, math.ceil((script:GetAttribute("Prochain") or 0) - workspace:GetServerTimeNow()))
	return string.format("%d:%02d", reste // 60, reste % 60)
end

-- appelle fn quand le stock ou les achats du joueur changent
function Stock.surChangement(joueur, fn)
	script.AttributeChanged:Connect(fn)
	joueur.AttributeChanged:Connect(fn)
end

---------------------------------------------------------------- SERVEUR seulement

-- n° du tirage en cours : le même sur tous les serveurs (heure UTC)
function Stock.cycle()
	return os.time() // Stock.DUREE
end

-- d = données sauvegardées du joueur (Economie.donnees)
function Stock.marquerAchat(joueur, nom, d)
	local cycle = script:GetAttribute("Cycle")
	if d then
		if not d.achatsStock or d.achatsStock.cycle ~= cycle then
			d.achatsStock = { cycle = cycle, noms = {} } -- tirage précédent : on repart de zéro
		end
		d.achatsStock.noms[nom] = true
	end
	joueur:SetAttribute("Achete" .. cle(nom), true)
end

-- à l'arrivée sur un serveur : remet les achats déjà faits pendant ce tirage (même sur un autre serveur)
function Stock.restaurer(joueur, d)
	local a = d and d.achatsStock
	if a and a.cycle == script:GetAttribute("Cycle") then
		for nom in a.noms do
			joueur:SetAttribute("Achete" .. cle(nom), true)
		end
	end
end

function Stock.tirer(cycle)
	local hasard = Random.new(cycle) -- même n° de tirage = même stock sur tous les serveurs
	for _, o in objets do
		script:SetAttribute(cle(o.nom), hasard:NextNumber() * 100 < o.chance) -- 100 = toujours, 0 = jamais
	end
	for _, j in Players:GetPlayers() do
		for nomAttr in j:GetAttributes() do
			if nomAttr:sub(1, 6) == "Achete" then j:SetAttribute(nomAttr, nil) end
		end
	end
	script:SetAttribute("Cycle", cycle)
	script:SetAttribute("Prochain", (cycle + 1) * Stock.DUREE)
end

return Stock
