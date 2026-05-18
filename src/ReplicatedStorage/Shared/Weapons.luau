--!strict
-- Weapon catalog. IDs are stable strings — never reuse.
-- Named after real Roman/Greek gladiator and Odyssey-era arms.

export type Weapon = {
	id: string,
	name: string,
	class: "Melee" | "Ranged" | "Throwing",
	damage: number,
	speed: number,        -- attacks per second
	range: number,        -- studs
	priceDenarii: number?,
	priceAurei: number?,
	priceRobux: number?,  -- if directly sold for Robux (rare; usually cosmetics)
	rarity: "Common" | "Rare" | "Epic" | "Legendary" | "Mythic",
	unlockRank: number,   -- career rank required, 0 = available immediately
	description: string,
}

local Weapons: { [string]: Weapon } = {
	-- Starter weapons — one of these is granted via the ChooseStarter picker
	-- on the player's first session. All Common rarity, no rank gate.
	gladius = {
		id = "gladius", name = "Gladius",
		class = "Melee", damage = 18, speed = 1.6, range = 7,
		priceDenarii = 0, rarity = "Common", unlockRank = 0,
		description = "The short Roman sword. Disciplined, deadly, dependable.",
	},
	hasta = {
		id = "hasta", name = "Hasta",
		class = "Melee", damage = 20, speed = 1.2, range = 10,
		priceDenarii = 0, rarity = "Common", unlockRank = 0,
		description = "Roman thrusting spear. Slower, but reaches further.",
	},
	simple_bow = {
		id = "simple_bow", name = "Practice Bow",
		class = "Ranged", damage = 22, speed = 0.9, range = 70,
		priceDenarii = 0, rarity = "Common", unlockRank = 0,
		description = "A plain ash bow. Strike from range while you still can.",
	},
	-- Melee progression
	spatha = {
		id = "spatha", name = "Spatha",
		class = "Melee", damage = 24, speed = 1.3, range = 8,
		priceDenarii = 800, rarity = "Common", unlockRank = 1,
		description = "Longer cavalry blade. Slower swing, longer reach.",
	},
	trident = {
		id = "trident", name = "Trident of the Retiarius",
		class = "Melee", damage = 30, speed = 1.1, range = 10,
		priceDenarii = 1500, rarity = "Rare", unlockRank = 3,
		description = "Three-pronged spear paired with the net. Crowd favorite.",
	},
	sica = {
		id = "sica", name = "Sica",
		class = "Melee", damage = 22, speed = 1.9, range = 6,
		priceDenarii = 1200, rarity = "Rare", unlockRank = 2,
		description = "Curved dagger of the Thracian. Punishes turtling foes.",
	},
	pugio = {
		id = "pugio", name = "Pugio",
		class = "Melee", damage = 14, speed = 2.5, range = 5,
		priceDenarii = 500, rarity = "Common", unlockRank = 1,
		description = "Legionnaire dagger. Fast and brutal up close.",
	},
	hoplon_spear = {
		id = "hoplon_spear", name = "Doru of Ithaca",
		class = "Melee", damage = 28, speed = 1.2, range = 11,
		priceDenarii = 1800, rarity = "Rare", unlockRank = 4,
		description = "Long spear in the style of Odysseus. Outranges most blades.",
	},
	flail = {
		id = "flail", name = "Scorpion Flail",
		class = "Melee", damage = 34, speed = 0.9, range = 8,
		priceDenarii = 3000, rarity = "Epic", unlockRank = 6,
		description = "Spiked head on a chain. Ignores 40% of shield block.",
	},

	-- Ranged
	pilum = {
		id = "pilum", name = "Pilum",
		class = "Throwing", damage = 40, speed = 0.7, range = 60,
		priceDenarii = 1000, rarity = "Common", unlockRank = 2,
		description = "Heavy javelin. Bends on impact, sticks in shields.",
	},
	hunting_bow = {
		id = "hunting_bow", name = "Bow of Penelope's Suitors",
		class = "Ranged", damage = 32, speed = 1.0, range = 90,
		priceDenarii = 2200, rarity = "Rare", unlockRank = 4,
		description = "Only the worthy may string it. (Anyone can in this arena.)",
	},
	composite_bow = {
		id = "composite_bow", name = "Scythian Composite Bow",
		class = "Ranged", damage = 28, speed = 1.4, range = 85,
		priceDenarii = 2800, rarity = "Epic", unlockRank = 5,
		description = "Faster nock, longer flight. Steppe-warrior favorite.",
	},
	plumbata = {
		id = "plumbata", name = "Plumbata Darts",
		class = "Throwing", damage = 18, speed = 2.0, range = 45,
		priceDenarii = 900, rarity = "Common", unlockRank = 2,
		description = "Lead-weighted darts. Saturate ground around the target.",
	},

	-- Legendary & mythic
	emperors_blade = {
		id = "emperors_blade", name = "Emperor's Gladius",
		class = "Melee", damage = 36, speed = 1.8, range = 7,
		priceAurei = 250, rarity = "Legendary", unlockRank = 25,
		description = "A blade fit for Marcus Aurelius. Glows in the sand.",
	},
	odyssean_bow = {
		id = "odyssean_bow", name = "Odyssean Greatbow",
		class = "Ranged", damage = 55, speed = 0.8, range = 110,
		priceAurei = 400, rarity = "Legendary", unlockRank = 30,
		description = "Punches through twelve axe heads. Or one champion.",
	},
	hades_warglaive = {
		id = "hades_warglaive", name = "Warglaive of Hades",
		class = "Melee", damage = 48, speed = 1.5, range = 9,
		priceRobux = 499, rarity = "Mythic", unlockRank = 0,
		description = "Forged in the Underworld. Premium cosmetic + power.",
	},
}

function Weapons.get(id: string): Weapon?
	return Weapons[id]
end

function Weapons.list(): { Weapon }
	local list: { Weapon } = {}
	for _, w in Weapons do
		if typeof(w) == "table" then
			table.insert(list, w)
		end
	end
	return list
end

return Weapons
