-- RafraichirStock (SERVEUR) : nouveau stock dans les boutiques toutes les 5 minutes (voir ReplicatedStorage.Stock)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stock = require(ReplicatedStorage.Stock)
local Economie = require(script.Parent.Economie)

Stock.tirer(Stock.cycle())
Economie.quandCharge(function(joueur)
	Stock.restaurer(joueur, Economie.donnees(joueur))
end)

while true do
	task.wait(math.max(1, (Stock.cycle() + 1) * Stock.DUREE - os.time()))
	if Stock.cycle() ~= ReplicatedStorage.Stock:GetAttribute("Cycle") then -- jamais deux fois le même tirage
		Stock.tirer(Stock.cycle())
	end
end
