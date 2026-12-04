-- ApparenceBonbon (SERVEUR) : le nom et le look d'un bonbon unique (taille + mutations).
-- Utilisé sur l'arbre (Plantation) et dans la main du joueur (Economie).

local Apparence = {}

-- Nom affiché, ex. "Sugar-Coated Cosmic Jelly Bean"
function Apparence.nomComplet(nom, mutations)
	local mots = table.clone(mutations)
	table.insert(mots, nom)
	return table.concat(mots, " ")
end

-- Petites particules autour d'un bonbon muté
local function particules(piece, couleur, vitesse, gravite)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(couleur)
	e.Size = NumberSequence.new(0.3)
	e.Rate = 12
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Speed = NumberRange.new(vitesse)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, gravite, 0)
	e.LightEmission = 0.6
	e.Parent = piece
end

local function lumiere(piece, couleur)
	local l = Instance.new("PointLight")
	l.Color = couleur
	l.Range = 6
	l.Brightness = 1.5
	l.Parent = piece
end

local function teinter(pieces, couleur, force)
	for _, p in pieces do p.Color = p.Color:Lerp(couleur, force) end
end

-- Change l'apparence selon les mutations (elles se cumulent). pieces = les BaseParts du bonbon
function Apparence.montrerMutations(pieces, mutations)
	local principale = pieces[1]
	for _, mutation in mutations do
		if mutation == "Sugar-Coated" then
			particules(principale, Color3.new(1, 1, 1), 0.5, -1)
		elseif mutation == "Caramelized" then
			teinter(pieces, Color3.fromRGB(205, 125, 40), 0.45)
		elseif mutation == "Sour Burst" then
			particules(principale, Color3.fromRGB(190, 255, 60), 1.5, 2)
		elseif mutation == "Frosted Neon" then
			teinter(pieces, Color3.fromRGB(120, 255, 255), 0.35)
			lumiere(principale, Color3.fromRGB(120, 255, 255))
		elseif mutation == "Chocolate-Dipped" then
			teinter(pieces, Color3.fromRGB(80, 45, 25), 0.6)
		elseif mutation == "Cosmic" then
			particules(principale, Color3.fromRGB(200, 140, 255), 1, 0)
			lumiere(principale, Color3.fromRGB(170, 110, 255))
		end
	end
end

return Apparence
