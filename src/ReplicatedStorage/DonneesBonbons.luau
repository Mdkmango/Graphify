-- DonneesBonbons
-- La liste officielle des raretés et des bonbons du jeu.
-- Tous les scripts (tapis, boutique, récolte...) lisent ces infos ici,
-- comme ça on ne change un prix ou une chance qu'à un seul endroit.

local Donnees = {}

-- Raretés, de la plus commune à la plus rare
-- pousse = secondes pour qu'un bonbon repousse après la cueillette
-- arbre = secondes pour qu'un arbre 1x devienne adulte (plus long pour les raretés hautes ; × racine de sa taille)
Donnees.Raretes = {
	{ nom = "Common",    couleur = Color3.fromRGB(200, 200, 205), pousse = 30,   arbre = 2 * 60 },
	{ nom = "Uncommon",  couleur = Color3.fromRGB(110, 210, 110), pousse = 60,   arbre = 5 * 60 },
	{ nom = "Rare",      couleur = Color3.fromRGB(80, 150, 255),  pousse = 180,  arbre = 15 * 60 },
	{ nom = "Epic",      couleur = Color3.fromRGB(170, 90, 255),  pousse = 480,  arbre = 45 * 60 },
	{ nom = "Legendary", couleur = Color3.fromRGB(255, 195, 40),  pousse = 1200, arbre = 2 * 3600 },
	{ nom = "Mythic",    couleur = Color3.fromRGB(190, 20, 45),   pousse = 2700, arbre = 6 * 3600 },
	{ nom = "Radiant",   couleur = Color3.fromRGB(255, 255, 255), pousse = 3600, arbre = 12 * 3600 }, -- affiché en arc-en-ciel
}

-- Bonbons : nom affiché (en anglais), rareté, prix du sachet,
-- chance = % d'apparition sur le tapis (le total de tous les bonbons doit faire 100)
Donnees.Bonbons = {
	{ nom = "Jelly Bean",        rarete = "Common",    prix = 100,     chance = 22 },
	{ nom = "Gumdrop",           rarete = "Common",    prix = 250,     chance = 17 },
	{ nom = "Licorice Twist",    rarete = "Common",    prix = 500,     chance = 11 },
	{ nom = "Gummy Worm",        rarete = "Uncommon",  prix = 5e3,     chance = 13 },
	{ nom = "Sour Drop",         rarete = "Uncommon",  prix = 12.5e3,  chance = 9 },
	{ nom = "Marshmallow Puff",  rarete = "Uncommon",  prix = 25e3,    chance = 6 },
	{ nom = "Caramel Chew",      rarete = "Rare",      prix = 250e3,   chance = 7 },
	{ nom = "Rock Candy",        rarete = "Rare",      prix = 600e3,   chance = 4.5 },
	{ nom = "Swirl Lollipop",    rarete = "Rare",      prix = 1.2e6,   chance = 2.5 },
	{ nom = "Fizzy Cola Bottle", rarete = "Epic",      prix = 15e6,    chance = 2.8 },
	{ nom = "Chocolate Truffle", rarete = "Epic",      prix = 35e6,    chance = 1.8 },
	{ nom = "Bubblegum Blossom", rarete = "Epic",      prix = 75e6,    chance = 0.9 },
	{ nom = "Rainbow Drop",      rarete = "Legendary", prix = 1e9,     chance = 1.4 },
	{ nom = "Golden Candy",      rarete = "Legendary", prix = 3e9,     chance = 0.6 },
	{ nom = "Starlight Fudge",   rarete = "Mythic",    prix = 100e9,   chance = 0.3 },
	{ nom = "Dragon Fire Gummy", rarete = "Mythic",    prix = 250e9,   chance = 0.15 },
	{ nom = "Aurora Candy",      rarete = "Radiant",   prix = 25e12,   chance = 0.05 },
}

-- Règles de la plantation (décidées avec l'utilisateur)
Donnees.BONBONS_PAR_ARBRE = 3 -- un arbre adulte porte jusqu'à 3 bonbons
Donnees.ARBRES_MAX = 30       -- par champ
Donnees.REVENTE = 0.10        -- un bonbon se vend 10 % du prix de son sachet (× sa taille)

-- Taille d'un arbre planté (décidée avec l'utilisateur) : de 1x à 100x, 100x = 1 chance sur 100 000.
-- P(taille >= x) = x^-2.5 : ≥2x 17.7 %, ≥5x 1.8 %, ≥10x 0.32 %. u = tirage dans ]0, 1] (pour les tests)
function Donnees.tirerTailleArbre(u)
	u = u or 1 - math.random()
	return math.min(100, math.round(u ^ -0.4 * 100) / 100)
end

-- Temps pour qu'un arbre devienne adulte : selon sa rareté (arbre), et plus il est grand, plus il est long
-- (× racine de sa taille : 4x = 2 fois plus long, 100x = 10 fois plus long). Les bonbons repoussent ensuite au rythme "pousse".
function Donnees.dureePousseArbre(nom, taille)
	return math.round(Donnees.rarete(Donnees.bonbon(nom).rarete).arbre * math.sqrt(taille or 1))
end

-- Taille d'un bonbon par rapport à son arbre (paliers décidés avec l'utilisateur, total 100 %)
-- bonbon = taille de l'arbre × palier (× bonus des pets) ; son prix suit sa taille
Donnees.PaliersFruit = {
	{ mult = 1, chance = 75 }, { mult = 1.5, chance = 15 }, { mult = 2, chance = 6 }, { mult = 3, chance = 2.5 },
	{ mult = 5, chance = 1 }, { mult = 10, chance = 0.4 }, { mult = 15, chance = 0.1 },
}
function Donnees.tirerFacteurFruit()
	local r = math.random() * 100
	for _, p in Donnees.PaliersFruit do
		r -= p.chance
		if r < 0 then return p.mult end
	end
	return 1
end

-- auto-vérification des tirages de taille
assert(Donnees.tirerTailleArbre(1) == 1 and Donnees.tirerTailleArbre(1e-5) == 100 and Donnees.tirerTailleArbre(1e-9) == 100, "tirerTailleArbre: bounds")
do
	local total = 0
	for _, p in Donnees.PaliersFruit do total += p.chance end
	assert(math.abs(total - 100) < 1e-9, "PaliersFruit: chances must add up to 100")
end

-- Mutations (décidées avec l'utilisateur) : chacune est tirée séparément pour chaque bonbon qui mûrit,
-- donc un bonbon peut en avoir plusieurs (les multiplicateurs se multiplient).
-- chance en % ; mult = multiplie la valeur du bonbon
Donnees.Mutations = {
	{ nom = "Sugar-Coated",     chance = 8,   mult = 2 },
	{ nom = "Caramelized",      chance = 4,   mult = 3 },
	{ nom = "Sour Burst",       chance = 2,   mult = 4 },
	{ nom = "Frosted Neon",     chance = 1,   mult = 5 },
	{ nom = "Chocolate-Dipped", chance = 0.5, mult = 6 },
	{ nom = "Cosmic",           chance = 0.1, mult = 10 },
}

-- Tire les mutations d'un bonbon. bonus = 0.05 pour "+5 %" : chaque chance est multipliée par 1.05
function Donnees.tirerMutations(bonus)
	local liste = {}
	for _, m in Donnees.Mutations do
		if math.random() * 100 < m.chance * (1 + (bonus or 0)) then
			table.insert(liste, m.nom)
		end
	end
	return liste
end

-- Multiplicateur total d'une liste de mutations ({} = 1)
function Donnees.multMutations(liste)
	local total = 1
	for _, nom in liste do
		for _, m in Donnees.Mutations do
			if m.nom == nom then total *= m.mult end
		end
	end
	return total
end

-- auto-vérification : une faute de nom dans les mutations casserait les prix sans prévenir
assert(Donnees.multMutations({ "Sugar-Coated", "Cosmic" }) == 20, "multMutations: mutation names changed?")
assert(#Donnees.tirerMutations(-1) == 0, "tirerMutations: a 0% chance must never roll")

-- Retrouve les infos d'un bonbon par son nom
function Donnees.bonbon(nom)
	for _, b in Donnees.Bonbons do
		if b.nom == nom then
			return b
		end
	end
	return nil
end

-- Retrouve les infos d'une rareté par son nom
function Donnees.rarete(nom)
	for _, r in Donnees.Raretes do
		if r.nom == nom then
			return r
		end
	end
	return nil
end

return Donnees
