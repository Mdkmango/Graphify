-- GestionChamps
-- Donne à chaque joueur qui arrive son propre champ de barbe à papa,
-- et le libère quand il quitte le jeu.
-- Ce script tourne sur le SERVEUR : c'est lui qui décide, pas le joueur.

local Players = game:GetService("Players")
local dossierChamps = workspace:WaitForChild("Champs")

-- Cherche un champ dont l'attribut "Proprietaire" vaut 0 (= libre)
local function trouverChampLibre()
	for _, champ in dossierChamps:GetChildren() do
		if champ:GetAttribute("Proprietaire") == 0 then
			return champ
		end
	end
	return nil
end

-- Retrouve le champ qui appartient à ce joueur
local function champDuJoueur(joueur)
	for _, champ in dossierChamps:GetChildren() do
		if champ:GetAttribute("Proprietaire") == joueur.UserId then
			return champ
		end
	end
	return nil
end

local function quandJoueurArrive(joueur)
	local champ = trouverChampLibre()
	if not champ then
		warn("Plus de champ libre pour " .. joueur.Name)
		return
	end

	champ:SetAttribute("Proprietaire", joueur.UserId)
	champ.Sol.Panneau.Texte.Text = joueur.DisplayName .. "'s Plot"
	-- Le joueur apparaîtra (et réapparaîtra) sur son propre champ
	joueur.RespawnLocation = champ.Apparition
end

local function quandJoueurPart(joueur)
	local champ = champDuJoueur(joueur)
	if champ then
		champ:SetAttribute("Proprietaire", 0)
		champ.Sol.Panneau.Texte.Text = "Free Plot"
	end
end

Players.PlayerAdded:Connect(quandJoueurArrive)
Players.PlayerRemoving:Connect(quandJoueurPart)

-- Les joueurs déjà là avant que ce script démarre (arrive en test dans Studio)
for _, joueur in Players:GetPlayers() do
	quandJoueurArrive(joueur)
end
