-- BoutonsBonbons (côté joueur) : sur chaque bonbon mûr, montre seulement les boutons qui te concernent.
-- Ton arbre : Harvest, ou Lock si tu tiens un Candy Lock ; Skip pendant la pousse. L'arbre d'un autre : Steal.
-- Le serveur revérifie tout : ce script ne fait que cacher des boutons.

local Players = game:GetService("Players")
local joueur = Players.LocalPlayer
local champs = workspace:WaitForChild("Champs")

local function tientCadenas()
	local outil = joueur.Character and joueur.Character:FindFirstChildOfClass("Tool")
	return outil ~= nil and outil:GetAttribute("Nom") == "Candy Lock"
end

local function regler(bouton)
	if bouton.Name ~= "Recolter" and bouton.Name ~= "Voler" and bouton.Name ~= "Proteger" and bouton.Name ~= "Passer" then return end
	local arbre = bouton.Parent
	while arbre and arbre:GetAttribute("Proprietaire") == nil do arbre = arbre.Parent end
	if not arbre then return end
	local aMoi = arbre:GetAttribute("Proprietaire") == joueur.UserId
	if bouton.Name == "Recolter" then
		bouton.Enabled = aMoi and not tientCadenas()
	elseif bouton.Name == "Passer" then -- Skip : seulement sur ton arbre
		bouton.Enabled = aMoi
	elseif bouton.Name == "Voler" then
		bouton.Enabled = not aMoi
	else
		bouton.Enabled = aMoi and tientCadenas()
	end
end

local function toutRegler()
	for _, d in champs:GetDescendants() do
		if d:IsA("ProximityPrompt") then regler(d) end
	end
end

champs.DescendantAdded:Connect(function(d)
	if d:IsA("ProximityPrompt") then task.defer(regler, d) end
end)

-- prendre ou ranger un objet change les boutons (Lock à la place de Harvest)
local function surPersonnage(perso)
	perso.ChildAdded:Connect(toutRegler)
	perso.ChildRemoved:Connect(toutRegler)
	toutRegler()
end
if joueur.Character then surPersonnage(joueur.Character) end
joueur.CharacterAdded:Connect(surPersonnage)
