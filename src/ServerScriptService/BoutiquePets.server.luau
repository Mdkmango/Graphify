-- BoutiquePets (SERVEUR)
-- Achat d'un œuf : on vérifie tout, on paie, et l'œuf va dans l'inventaire du joueur.
-- Il faudra ensuite le poser sur son champ pour qu'il éclose (voir le script Eclosion).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economie = require(script.Parent.Economie)
local DonneesPets = require(ReplicatedStorage.DonneesPets)
local Stock = require(ReplicatedStorage.Stock)
local messageJoueur = ReplicatedStorage:WaitForChild("MessageJoueur")

local stand = workspace:WaitForChild("Boutiques"):WaitForChild("BoutiquePets")
local DISTANCE_MAX = 25

local acheter = Instance.new("RemoteEvent")
acheter.Name = "AcheterOeuf"
acheter.Parent = ReplicatedStorage

local enCours = {} -- un achat à la fois par joueur (évite les doubles clics)

acheter.OnServerEvent:Connect(function(joueur, nomOeuf)
	local oeuf = typeof(nomOeuf) == "string" and DonneesPets.oeuf(nomOeuf)
	if not oeuf or enCours[joueur] then return end

	local racine = joueur.Character and joueur.Character:FindFirstChild("HumanoidRootPart")
	if not racine or (racine.Position - stand.PrimaryPart.Position).Magnitude > DISTANCE_MAX then
		return
	end

	if Stock.etat(joueur, oeuf.nom) ~= "dispo" then return end -- pas en stock, ou déjà acheté pendant ce tirage

	enCours[joueur] = true
	if Economie.payer(joueur, oeuf.prix) then
		Stock.marquerAchat(joueur, oeuf.nom, Economie.donnees(joueur))
		Economie.ajouterOeuf(joueur, oeuf.nom, 1)
		messageJoueur:FireClient(joueur, "You bought a <b>" .. oeuf.nom .. "</b>! Place it on your plot to hatch it.")
	else
		messageJoueur:FireClient(joueur, '<font color="#ff7070">Not enough Cash!</font>')
	end
	task.wait(0.3)
	enCours[joueur] = nil
end)
