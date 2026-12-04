-- Teleportation (SERVEUR) : les boutons du haut de l'écran (Sell / Home / Tools).
-- Le client envoie seulement le NOM de la destination ; c'est le serveur qui calcule où aller.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local OutilsChamp = require(script.Parent.OutilsChamp)
local messageJoueur = ReplicatedStorage:WaitForChild("MessageJoueur")

local ATTENTE = 2 -- secondes entre deux téléportations (même valeur dans le LocalScript BarreHaut)

local teleporter = Instance.new("RemoteEvent")
teleporter.Name = "Teleporter"
teleporter.Parent = ReplicatedStorage

local dernier = {} -- [joueur] = heure de la dernière téléportation

-- Devant le comptoir d'un stand, tourné vers lui
local function devantStand(nomStand)
	local stand = workspace.Boutiques[nomStand]
	local comptoir = stand.Comptoir.Position
	local centre = stand:GetBoundingBox().Position
	local devant = ((comptoir - centre) * Vector3.new(1, 0, 1)).Unit -- le côté où est le comptoir
	local pos = Vector3.new(comptoir.X, 3.5, comptoir.Z) + devant * 6
	return CFrame.lookAt(pos, Vector3.new(comptoir.X, 3.5, comptoir.Z))
end

local DESTINATIONS = {
	Sell = function() return devantStand("StandVente") end,
	Tools = function() return devantStand("BoutiqueOutils") end,
	Home = function(joueur)
		local champ = OutilsChamp.champDe(joueur)
		return champ and champ.Apparition.CFrame + Vector3.new(0, 3, 0)
	end,
}

teleporter.OnServerEvent:Connect(function(joueur, destination)
	local calcul = typeof(destination) == "string" and DESTINATIONS[destination]
	local racine = joueur.Character and joueur.Character:FindFirstChild("HumanoidRootPart")
	if not calcul or not racine then return end
	if os.clock() - (dernier[joueur] or 0) < ATTENTE then return end
	local cible = calcul(joueur)
	if not cible then
		messageJoueur:FireClient(joueur, '<font color="#ff7070">You don\'t have a plot yet!</font>')
		return
	end
	dernier[joueur] = os.clock()
	joueur.Character:PivotTo(cible)
end)

game:GetService("Players").PlayerRemoving:Connect(function(joueur)
	dernier[joueur] = nil
end)
