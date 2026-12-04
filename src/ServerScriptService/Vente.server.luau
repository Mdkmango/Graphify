-- Vente (SERVEUR) : un cercle au sol devant le stand "SELL" (workspace.Boutiques.CercleVente).
-- Quand le joueur marche dessus, son menu de vente s'ouvre (LocalScript MenuVente).
-- Le client demande seulement QUOI vendre ; ici on vérifie qu'il est sur le cercle et on calcule les prix.
--  - bonbon : prix fixé à la cueillette, + bonus des pets (Golden Hamster : 1 % de chance de x10)
--  - pet : prix de base de sa rareté × sa taille (DonneesPets.prixVente)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Economie = require(script.Parent.Economie)
local EffetsPets = require(script.Parent.EffetsPets)
local DonneesPets = require(ReplicatedStorage.DonneesPets)
local formater = require(ReplicatedStorage.FormatNombre)
local messageJoueur = ReplicatedStorage:WaitForChild("MessageJoueur")

local cercle = workspace:WaitForChild("Boutiques"):WaitForChild("CercleVente")
local PORTEE = 12 -- studs autour du centre du cercle (plus large que le cercle : le réseau a du retard)

local vendre = Instance.new("RemoteEvent")
vendre.Name = "Vendre" -- (action, id) : "candy" id | "pet" id | "allCandies" | "allPets"
vendre.Parent = ReplicatedStorage

local attente = {} -- petit verrou anti double-clic par joueur

local function rouge(texte) return '<font color="#ff7070">' .. texte .. "</font>" end

vendre.OnServerEvent:Connect(function(joueur, action, id)
	if typeof(action) ~= "string" or attente[joueur] then return end
	local racine = joueur.Character and joueur.Character:FindFirstChild("HumanoidRootPart")
	if not racine or (racine.Position - cercle.Position).Magnitude > PORTEE then return end -- pas au stand : refus
	attente[joueur] = true
	task.delay(0.25, function() attente[joueur] = nil end)

	if action == "candy" or action == "allCandies" then
		local b = EffetsPets.bonus(joueur)
		local jackpots = 0
		local gain, nb = Economie.vendre(joueur, "bonbons", function(bonbon)
			return action == "allCandies" or bonbon.id == id
		end, function(bonbon)
			local prix = bonbon.valeur * (1 + b.vente)
			if math.random() < b.jackpot then
				jackpots += 1
				return prix * 10 -- ce bonbon rapporte 10 fois son prix
			end
			return prix
		end)
		if nb == 0 then
			messageJoueur:FireClient(joueur, rouge("You have no candies to sell. Harvest your trees first!"))
		else
			messageJoueur:FireClient(joueur, "Sold <b>" .. nb .. "</b> " .. (nb > 1 and "candies" or "candy") .. " for <b>" .. formater(gain) .. " Cash</b>!"
				.. (jackpots > 0 and (" <b>Golden Hoard x10</b> on " .. jackpots .. "!") or ""))
		end
	elseif action == "pet" or action == "allPets" then
		-- "Sell all pets" garde les pets équipés ; un pet équipé se vend seulement un par un
		local gain, nb = Economie.vendre(joueur, "pets", function(pet)
			if action == "allPets" then return not pet.equipe end
			return pet.id == id
		end, function(pet)
			return DonneesPets.prixVente(pet.nom, pet.taille)
		end)
		if nb == 0 then
			messageJoueur:FireClient(joueur, rouge(action == "allPets" and "No pets to sell (equipped pets are kept)." or "This pet is not yours anymore."))
		else
			messageJoueur:FireClient(joueur, "Sold <b>" .. nb .. "</b> " .. (nb > 1 and "pets" or "pet") .. " for <b>" .. formater(gain) .. " Cash</b>!")
		end
	end
end)

Players.PlayerRemoving:Connect(function(joueur) attente[joueur] = nil end)
