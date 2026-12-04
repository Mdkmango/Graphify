-- EffetsPets (SERVEUR) : additionne les passifs des pets équipés d'un joueur.
-- Les nombres ici sont ceux affichés dans DonneesPets (effet). Décisions de l'utilisateur :
--  - un pet plus gros a un passif plus fort (jusqu'à +50 % pour le plus gros possible)
--  - deux pets identiques équipés : les bonus s'additionnent
-- mutation = chances de mutation × (1 + mutation) ; valeurMutation = un bonbon muté vaut × (1 + valeurMutation)

local EffetsPets = {}

local Economie -- chargé plus tard (évite une boucle de require)

-- Force du passif selon la taille du pet (la formule est dans DonneesPets, partagée avec la fenêtre des pets)
EffetsPets.force = require(game:GetService("ReplicatedStorage").DonneesPets).force

-- Ce que fait chaque pet, pour une force de 1
-- croissance / croissanceRare / taille / vente / venteRare : en fraction (0.03 = +3 %)
local PASSIFS = {
	["Gummy Bear Cub"]     = { croissance = 0.03 },
	["Jelly Slime"]        = { doubleRecolte = 0.02 },
	["Licorice Snail"]     = { murissement = 0.01 },           -- +1 % toutes les 2 min sur l'arbre (max 8 %)
	["Marshmallow Bunny"]  = { taille = 0.15 },
	["Sour Frog"]          = { saut = 60 },                    -- toutes les 3 min : 1 arbre au hasard gagne 60 s
	["Caramel Fox"]        = { vente = 0.15 },
	["Candy Raccoon"]      = { reductionTapis = 0.10, packGratuit = 0.05 },
	["Chocolate Turtle"]   = { croissanceRare = 0.15, venteRare = 0.10 },
	["Cotton Candy Sheep"] = { croissance = 0.20, taille = 0.10 },
	["Bubblegum Octopus"]  = { cueilletteAuto = 1 },          -- 1 bonbon mûr cueilli toutes les 20 s
	["Lollipop Owl"]       = { mutation = 0.05, valeurMutation = 0.5 },
	["Golden Hamster"]     = { vente = 0.25, jackpot = 0.01 }, -- 1 % de chance qu'un bonbon vendu paie x10
	["Sugar Dragon"]       = { vente = 0.30, souffle = 120 },  -- toutes les 10 min : tous les arbres gagnent 120 s
	["Aurora Unicorn"]     = { croissance = 0.25, taille = 0.25, amelioration = 0.10, mutation = 0.10 },
}
EffetsPets.PASSIFS = PASSIFS

-- Renvoie le total des bonus des pets équipés (0 si aucun)
function EffetsPets.bonus(joueur)
	Economie = Economie or require(script.Parent.Economie)
	local total = {
		croissance = 0, croissanceRare = 0, doubleRecolte = 0, murissement = 0, taille = 0, saut = 0,
		vente = 0, venteRare = 0, reductionTapis = 0, packGratuit = 0, cueilletteAuto = 0,
		jackpot = 0, souffle = 0, amelioration = 0, mutation = 0, valeurMutation = 0,
	}
	local d = Economie.donnees(joueur)
	for _, pet in d and d.pets or {} do
		if pet.equipe then
			local force = EffetsPets.force(pet.taille)
			for cle, valeur in PASSIFS[pet.nom] or {} do
				total[cle] += valeur * force
			end
		end
	end
	total.reductionTapis = math.min(total.reductionTapis, 0.5) -- sécurité : jamais plus de -50 %
	return total
end

-- Les raretés "Rare et plus" (pour la Chocolate Turtle)
local RARE_PLUS = { Rare = true, Epic = true, Legendary = true, Mythic = true, Radiant = true }
function EffetsPets.estRarePlus(rarete)
	return RARE_PLUS[rarete] == true
end

return EffetsPets
