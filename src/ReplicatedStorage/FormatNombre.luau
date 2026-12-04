-- FormatNombre
-- Transforme un grand nombre en texte court : 1500 -> "1.5K", 2500000 -> "2.5M"
-- K = mille, M = million, B = milliard (billion), T = mille milliards (trillion)

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi" }

local function formater(n)
	if n < 1000 then
		return tostring(math.floor(n))
	end
	local i = 1
	while n >= 1000 and i < #SUFFIXES do
		n /= 1000
		i += 1
	end
	-- on arrondit vers le bas : on n'affiche jamais plus que ce que le joueur a vraiment
	local texte
	if n >= 100 then
		texte = tostring(math.floor(n + 1e-9))
	elseif n >= 10 then
		texte = string.format("%.1f", math.floor(n * 10 + 1e-9) / 10)
	else
		texte = string.format("%.2f", math.floor(n * 100 + 1e-9) / 100)
	end
	if texte:find("%.") then
		texte = texte:gsub("0+$", ""):gsub("%.$", "") -- "1.50" -> "1.5", "2.00" -> "2"
	end
	return texte .. SUFFIXES[i]
end

-- petits contrôles au démarrage
assert(formater(999) == "999")
assert(formater(1000) == "1K")
assert(formater(12500) == "12.5K")
assert(formater(1.2e6) == "1.2M")
assert(formater(1999) == "1.99K")
assert(formater(25e12) == "25T")

return formater
