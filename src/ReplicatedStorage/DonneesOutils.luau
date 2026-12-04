-- DonneesOutils : la liste des outils vendus en boutique (source unique)
-- nom : affiché en jeu (anglais) | prix : en Cash | description : affichée dans la boutique
-- couleur : couleur de la carte dans la boutique
-- chance : % de chance d'être en boutique à chaque nouveau stock (toutes les 5 min, voir Stock)
-- Les effets seront branchés quand la plantation et la récolte existeront.

return {
	{
		nom = "Syrup Can",
		prix = 25e6,
		chance = 100,
		description = "Water a tree: cuts its remaining growth time by 5%.",
		couleur = Color3.fromRGB(255, 170, 90),
	},
	{
		nom = "Sugar Sprinkler",
		prix = 2.5e9,
		chance = 40,
		description = "Place it: nearby trees grow faster for 5 minutes.",
		couleur = Color3.fromRGB(110, 200, 255),
	},
	{
		nom = "Glitter Fertilizer",
		prix = 75e9,
		chance = 10,
		description = "Use on a tree: its next 9 candies get x1.5 mutation chance.",
		couleur = Color3.fromRGB(200, 120, 255),
	},
	{
		nom = "Candy Lock",
		prix = 1e12,
		chance = 3,
		description = "Protects one candy from thieves until it is harvested.",
		couleur = Color3.fromRGB(255, 215, 70),
	},
}
