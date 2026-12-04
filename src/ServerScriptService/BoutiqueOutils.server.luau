-- BoutiqueOutils (SERVEUR)
-- Reçoit les demandes d'achat de la fenêtre de la boutique et les vérifie toutes :
-- l'outil existe, le joueur est bien au stand, il a assez de Cash.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economie = require(script.Parent.Economie)
local Outils = require(ReplicatedStorage.DonneesOutils)
local Stock = require(ReplicatedStorage.Stock)
local messageJoueur = ReplicatedStorage:WaitForChild("MessageJoueur") -- créé par TapisRoulant

local stand = workspace:WaitForChild("Boutiques"):WaitForChild("BoutiqueOutils")
local DISTANCE_MAX = 25 -- studs autour du comptoir

local acheter = Instance.new("RemoteEvent")
acheter.Name = "AcheterOutil"
acheter.Parent = ReplicatedStorage

-- retrouve un outil par son nom (le client n'envoie que le nom, jamais le prix)
local parNom = {}
for _, outil in Outils do
	parNom[outil.nom] = outil
end

acheter.OnServerEvent:Connect(function(joueur, nom)
	local outil = typeof(nom) == "string" and parNom[nom]
	if not outil then return end

	local racine = joueur.Character and joueur.Character:FindFirstChild("HumanoidRootPart")
	if not racine or (racine.Position - stand.PrimaryPart.Position).Magnitude > DISTANCE_MAX then
		return
	end

	if Stock.etat(joueur, outil.nom) ~= "dispo" then return end -- pas en stock, ou déjà acheté pendant ce tirage

	if Economie.payer(joueur, outil.prix) then
		Stock.marquerAchat(joueur, outil.nom, Economie.donnees(joueur))
		Economie.ajouterOutil(joueur, outil.nom, 1)
		messageJoueur:FireClient(joueur, "You bought a <b>" .. outil.nom .. "</b>!")
	else
		messageJoueur:FireClient(joueur, '<font color="#ff7070">Not enough Cash!</font>')
	end
end)
