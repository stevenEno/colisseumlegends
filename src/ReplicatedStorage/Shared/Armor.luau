--!strict
-- Armor catalog. Tier raises max HP and reduces incoming damage.

export type Armor = {
	id: string,
	name: string,
	tier: number,            -- 0-5
	healthBonus: number,
	damageReduction: number, -- 0..1
	speedPenalty: number,    -- 0..1 (multiplier subtracted from move speed)
	priceDenarii: number?,
	priceAurei: number?,
	priceRobux: number?,
	rarity: "Common" | "Rare" | "Epic" | "Legendary" | "Mythic",
	unlockRank: number,
	description: string,
}

local Armor: { [string]: Armor } = {
	tunic = {
		id = "tunic", name = "Tunic",
		tier = 0, healthBonus = 0, damageReduction = 0, speedPenalty = 0,
		priceDenarii = 0, rarity = "Common", unlockRank = 0,
		description = "Cloth. You'll die in it, but you'll move quickly.",
	},
	subarmalis = {
		id = "subarmalis", name = "Subarmalis",
		tier = 1, healthBonus = 25, damageReduction = 0.08, speedPenalty = 0.02,
		priceDenarii = 400, rarity = "Common", unlockRank = 1,
		description = "Padded undergarment. The starting gladiator's friend.",
	},
	lorica_hamata = {
		id = "lorica_hamata", name = "Lorica Hamata",
		tier = 2, healthBonus = 50, damageReduction = 0.18, speedPenalty = 0.06,
		priceDenarii = 1500, rarity = "Rare", unlockRank = 2,
		description = "Roman chainmail. Reliable across centuries.",
	},
	lorica_segmentata = {
		id = "lorica_segmentata", name = "Lorica Segmentata",
		tier = 3, healthBonus = 75, damageReduction = 0.25, speedPenalty = 0.10,
		priceDenarii = 3200, rarity = "Epic", unlockRank = 4,
		description = "Banded plate of the legion. Iconic and effective.",
	},
	bronze_panoply = {
		id = "bronze_panoply", name = "Bronze Hoplite Panoply",
		tier = 3, healthBonus = 80, damageReduction = 0.22, speedPenalty = 0.08,
		priceDenarii = 3500, rarity = "Epic", unlockRank = 5,
		description = "Greek panoply — cuirass, greaves, helm. Built for the phalanx.",
	},
	champion_plate = {
		id = "champion_plate", name = "Champion's Plate",
		tier = 4, healthBonus = 110, damageReduction = 0.32, speedPenalty = 0.14,
		priceAurei = 200, rarity = "Legendary", unlockRank = 22,
		description = "Ceremonial plate for the arena's champion.",
	},
	ithacan_kingsmail = {
		id = "ithacan_kingsmail", name = "Ithacan King's Mail",
		tier = 4, healthBonus = 100, damageReduction = 0.30, speedPenalty = 0.10,
		priceAurei = 220, rarity = "Legendary", unlockRank = 24,
		description = "Mail of a returning king. The looters didn't see it coming.",
	},
	helios_aegis = {
		id = "helios_aegis", name = "Aegis of Helios",
		tier = 5, healthBonus = 150, damageReduction = 0.42, speedPenalty = 0.12,
		priceRobux = 599, rarity = "Mythic", unlockRank = 0,
		description = "Sunfire glints on every plate. A statement of dominance.",
	},
}

function Armor.get(id: string): Armor?
	return Armor[id]
end

function Armor.list(): { Armor }
	local list: { Armor } = {}
	for _, a in Armor do
		if typeof(a) == "table" then
			table.insert(list, a)
		end
	end
	return list
end

return Armor
