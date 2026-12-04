-- DonneesPets : la liste des pets et des œufs (source unique)
-- Textes affichés en jeu en anglais. Les effets des passifs seront branchés
-- quand la plantation / récolte / vente existeront.

local Donnees = {}

Donnees.MAX_EQUIPES = 2 -- nombre de pets équipés en même temps

-- poids : poids "normal" en kg. À l'ouverture de l'œuf, le poids réel varie (voir tirerPoids)
Donnees.Pets = {
	{ nom = "Gummy Bear Cub",     rarete = "Common",    poids = 1.0, passif = "Sticky Paws",     effet = "+3% growth speed." },
	{ nom = "Jelly Slime",        rarete = "Common",    poids = 0.8, passif = "Bouncy Harvest",  effet = "2% chance to harvest a candy twice." },
	{ nom = "Licorice Snail",     rarete = "Common",    poids = 0.6, passif = "Slow & Sweet",    effet = "Ripe candies left on the tree gain +1% value every 2 min (max +8%)." },
	{ nom = "Marshmallow Bunny",  rarete = "Uncommon",  poids = 1.2, passif = "Fluffy Growth",   effet = "+15% candy size." },
	{ nom = "Sour Frog",          rarete = "Uncommon",  poids = 0.9, passif = "Sour Leap",       effet = "Every 3 min, instantly grows a random tree by 1 min." },
	{ nom = "Caramel Fox",        rarete = "Rare",      poids = 2.5, passif = "Sly Seller",      effet = "+15% sell price." },
	{ nom = "Candy Raccoon",      rarete = "Rare",      poids = 2.2, passif = "Pack Rat",        effet = "-10% on conveyor packs, 5% chance of a free extra pack." },
	{ nom = "Chocolate Turtle",   rarete = "Rare",      poids = 3.0, passif = "Choco Shell",     effet = "Rare+ candies grow 15% faster and sell for 10% more." },
	{ nom = "Cotton Candy Sheep", rarete = "Epic",      poids = 4.0, passif = "Sugar Cloud",     effet = "+20% growth speed and +10% candy size." },
	{ nom = "Bubblegum Octopus",  rarete = "Epic",      poids = 3.5, passif = "Eight Hands",     effet = "Auto-harvests a ripe candy every 20 s." },
	{ nom = "Lollipop Owl",       rarete = "Legendary", poids = 2.0, passif = "Night Vision",    effet = "+5% mutation chance, mutations are worth x1.5." },
	{ nom = "Golden Hamster",     rarete = "Legendary", poids = 1.5, passif = "Golden Hoard",    effet = "+25% sell price, 1% chance a sold candy pays x10." },
	{ nom = "Sugar Dragon",       rarete = "Mythic",    poids = 6.0, passif = "Dragon Breath",   effet = "+30% sell price. Every 10 min, all your trees grow 2 min instantly." },
	{ nom = "Aurora Unicorn",     rarete = "Radiant",   poids = 5.0, passif = "Aurora Blessing", effet = "+25% growth, +25% size, +10% mutation. Packs may upgrade a rarity (10%)." },
}

-- couleur : couleur de l'œuf dans la boutique | duree : temps d'éclosion une fois posé (secondes)
-- chances : % par pet (total 100) | chance : % d'être en boutique à chaque nouveau stock (voir Stock)
Donnees.Oeufs = {
	{
		nom = "Common Egg", prix = 1e6, chance = 100, duree = 6 * 60, couleur = Color3.fromRGB(255, 225, 150),
		chances = { ["Gummy Bear Cub"] = 35, ["Jelly Slime"] = 30, ["Licorice Snail"] = 20, ["Marshmallow Bunny"] = 11, ["Sour Frog"] = 3.5, ["Caramel Fox"] = 0.5 },
	},
	{
		nom = "Rare Egg", prix = 250e6, chance = 30, duree = 30 * 60, couleur = Color3.fromRGB(110, 170, 255),
		chances = { ["Marshmallow Bunny"] = 28, ["Sour Frog"] = 24, ["Candy Raccoon"] = 20, ["Caramel Fox"] = 15, ["Chocolate Turtle"] = 9, ["Cotton Candy Sheep"] = 3.5, ["Bubblegum Octopus"] = 0.5 },
	},
	{
		nom = "Legendary Egg", prix = 25e9, chance = 5, duree = 90 * 60, couleur = Color3.fromRGB(255, 195, 40),
		chances = { ["Cotton Candy Sheep"] = 38, ["Bubblegum Octopus"] = 30, ["Lollipop Owl"] = 20, ["Golden Hamster"] = 9.5, ["Sugar Dragon"] = 2.3, ["Aurora Unicorn"] = 0.2 },
	},
}

-- Force du passif selon la taille du pet : taille 1 = x1, taille max 2.5 = x1.5, petite 0.8 = x0.93
function Donnees.force(taille)
	return 1 + ((taille or 1) - 1) / 3
end

local parNom = {}
for _, p in Donnees.Pets do parNom[p.nom] = p end
function Donnees.pet(nom) return parNom[nom] end

-- Revente au stand Sell : prix de base selon la rareté, × la taille du pet (un HUGE vaut plus).
-- Bien en dessous du prix des œufs : acheter un œuf pour revendre le pet ne rapporte jamais.
Donnees.PRIX_VENTE = { Common = 100e3, Uncommon = 300e3, Rare = 5e6, Epic = 50e6, Legendary = 2.5e9, Mythic = 10e9, Radiant = 50e9 }
function Donnees.prixVente(nom, taille)
	local pet = parNom[nom]
	return pet and math.floor(Donnees.PRIX_VENTE[pet.rarete] * (taille or 1)) or 0
end

local oeufParNom = {}
for _, o in Donnees.Oeufs do oeufParNom[o.nom] = o end
function Donnees.oeuf(nom) return oeufParNom[nom] end

-- Tire le pet qui sort d'un œuf, selon les chances de l'œuf (à appeler sur le SERVEUR)
function Donnees.tirerPet(oeuf)
	local noms = {}
	for nom in oeuf.chances do table.insert(noms, nom) end
	table.sort(noms, function(a, b) return oeuf.chances[a] > oeuf.chances[b] end) -- ordre fixe
	local tirage = math.random() * 100
	for _, nom in noms do
		tirage -= oeuf.chances[nom]
		if tirage <= 0 then return nom end
	end
	return noms[#noms]
end

-- Facteur de taille tiré à l'ouverture : souvent proche de 1, rarement énorme.
-- r^4 rend les gros tirages rares : 0.8 à 2.5, médiane ≈ 0.86
function Donnees.tirerFacteurTaille()
	return 0.8 + math.random() ^ 4 * 1.7
end

-- Vérifications au démarrage
for _, p in Donnees.Pets do
	assert(Donnees.PRIX_VENTE[p.rarete], p.nom .. " : pas de prix de vente pour la rareté " .. p.rarete)
end
assert(Donnees.prixVente("Caramel Fox", 2) == 10e6)
for _, o in Donnees.Oeufs do
	local total = 0
	for nomPet, c in o.chances do
		assert(parNom[nomPet], o.nom .. " : pet inconnu " .. nomPet)
		total += c
	end
	assert(math.abs(total - 100) < 0.001, o.nom .. " : les chances font " .. total .. " au lieu de 100")
end

return Donnees
