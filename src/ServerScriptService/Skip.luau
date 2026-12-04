-- Skip (SERVEUR) : passer une attente en Robux (pousse d'un arbre, éclosion d'un œuf).
-- Le prix dépend du temps qui reste : un Developer Product par palier.
-- Le paiement arrive dans ProcessReceipt (script Plantation), qui appelle Skip.paye.

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Economie = require(script.Parent.Economie)
local messageJoueur = ReplicatedStorage:WaitForChild("MessageJoueur")

local Skip = {}

-- jusqua = temps restant max (secondes) pour ce palier ; id = Developer Product "Skip timer" (créés le 2026-12-04)
-- prix = affichage ; remplacé au démarrage par le vrai prix lu sur Roblox
Skip.PALIERS = {
	{ jusqua = 5 * 60,       prix = 12,  id = 3739287641 },
	{ jusqua = 15 * 60,      prix = 25,  id = 3739287746 },
	{ jusqua = 30 * 60,      prix = 45,  id = 3739287754 },
	{ jusqua = 60 * 60,      prix = 69,  id = 3739287763 },
	{ jusqua = 3 * 3600,     prix = 119, id = 3739287771 },
	{ jusqua = 6 * 3600,     prix = 179, id = 3739287776 },
	{ jusqua = 12 * 3600,    prix = 249, id = 3739287785 },
	{ jusqua = math.huge,    prix = 349, id = 3739290135 },
}
task.spawn(function() -- le bouton affiche le vrai prix (si on le change sur le site, pas besoin de toucher au code)
	for _, p in Skip.PALIERS do
		local ok, infos = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, p.id, Enum.InfoType.Product)
		if ok and infos.PriceInRobux then p.prix = infos.PriceInRobux end
	end
end)

-- Le palier pour ce temps restant
function Skip.palier(restant)
	for _, p in Skip.PALIERS do
		if restant <= p.jusqua then return p end
	end
end

-- Le palier de ce produit Robux (nil si ce n'est pas un Skip)
function Skip.produit(id)
	for _, p in Skip.PALIERS do
		if p.id == id then return p end
	end
end

local enAttente = {} -- [joueur] = finir() de l'attente visée pendant l'achat

-- restant = secondes qui restent ; finir() finit l'attente et renvoie true (false s'il n'y avait plus rien à finir)
function Skip.demander(joueur, restant, finir)
	local d = Economie.donnees(joueur)
	if not d or restant <= 0 then return end
	local palier = Skip.palier(restant)
	if (d.creditSkip or 0) >= palier.prix then -- un Skip déjà payé mais raté : on l'utilise d'abord
		if finir() then
			d.creditSkip -= palier.prix
			messageJoueur:FireClient(joueur, "Paid with your skip credit!")
		end
		return
	end
	if palier.id == 0 then
		messageJoueur:FireClient(joueur, '<font color="#ff7070">Skipping isn\'t available yet!</font>')
		return
	end
	enAttente[joueur] = finir
	MarketplaceService:PromptProductPurchase(joueur, palier.id)
end

-- Après paiement. Si l'attente était déjà finie (ou l'objet retiré) pendant le paiement, rien n'est perdu :
-- le prix payé devient un crédit pour un prochain Skip (utilisable seulement sur un Skip qui ne coûte pas plus).
function Skip.paye(joueur, d, palier)
	local finir = enAttente[joueur]
	enAttente[joueur] = nil
	if finir and finir() then return end
	d.creditSkip = (d.creditSkip or 0) + palier.prix
	messageJoueur:FireClient(joueur, "It was already done, so you got <b>R$" .. palier.prix .. " of skip credit</b> for your next skip!")
end

Players.PlayerRemoving:Connect(function(joueur) enAttente[joueur] = nil end)

-- auto-vérification : paliers dans l'ordre, et chaque Robux achète plus de temps dans les gros paliers
for i = 2, #Skip.PALIERS - 1 do
	local a, b = Skip.PALIERS[i - 1], Skip.PALIERS[i]
	assert(b.jusqua > a.jusqua and b.prix > a.prix and b.jusqua / b.prix > a.jusqua / a.prix, "Skip.PALIERS: bad tier order")
end

return Skip
