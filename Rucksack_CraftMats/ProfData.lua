-- Rucksack / Professions: the materials every profession uses from 1 to 375 (29 Nov).
-- He: "for blacksmithing it doesn't work although I have items for it in my bags".
-- { material, the skill its first recipe needs, the skill its last recipe turns grey at }
-- An item is "still needed" while your skill is below the second number. English names (this client
-- is enUS); the numbers are close, not exact. Cooking's own list is per recipe (CookingData.lua).
-- Recipes you've read from a profession's window always count too.
local ns = Rucksack
if not ns or not ns.Cooking then return end

ns.Cooking.MATS = {
  bs = {
    { "Rough Stone", 1, 75 }, { "Copper Bar", 1, 150 }, { "Linen Cloth", 1, 75 }, { "Malachite", 50, 150 },
    { "Tigerseye", 50, 150 }, { "Coarse Stone", 65, 150 }, { "Bronze Bar", 65, 200 }, { "Silver Bar", 100, 200 },
    { "Shadowgem", 100, 175 }, { "Lesser Moonstone", 120, 200 }, { "Heavy Stone", 125, 200 }, { "Iron Bar", 125, 250 },
    { "Gold Bar", 150, 250 }, { "Steel Bar", 150, 260 }, { "Moss Agate", 150, 225 }, { "Solid Stone", 175, 250 },
    { "Mithril Bar", 175, 300 }, { "Citrine", 180, 260 }, { "Truesilver Bar", 200, 300 }, { "Aquamarine", 200, 270 },
    { "Elemental Earth", 200, 300 }, { "Elemental Fire", 200, 300 }, { "Star Ruby", 210, 300 },
    { "Heart of Fire", 225, 300 }, { "Core of Earth", 225, 300 }, { "Dense Stone", 250, 325 }, { "Thorium Bar", 250, 340 },
    { "Essence of Fire", 250, 325 }, { "Essence of Earth", 250, 325 }, { "Enchanted Thorium Bar", 280, 340 },
    { "Arcanite Bar", 275, 350 }, { "Fel Iron Bar", 300, 375 }, { "Adamantite Bar", 325, 375 }, { "Primal Fire", 325, 375 },
    { "Primal Earth", 325, 375 }, { "Primal Water", 325, 375 }, { "Eternium Bar", 330, 375 }, { "Felsteel Bar", 340, 375 },
    { "Khorium Bar", 350, 375 }, { "Hardened Adamantite Bar", 350, 375 },
  },
  mine = { -- (smelting)
    { "Copper Ore", 1, 75 }, { "Tin Ore", 65, 115 }, { "Silver Ore", 75, 125 }, { "Iron Ore", 125, 175 },
    { "Gold Ore", 155, 200 }, { "Mithril Ore", 175, 225 }, { "Truesilver Ore", 230, 275 }, { "Dark Iron Ore", 230, 300 },
    { "Thorium Ore", 250, 300 }, { "Fel Iron Ore", 300, 350 }, { "Adamantite Ore", 325, 375 }, { "Eternium Ore", 350, 375 },
    { "Khorium Ore", 375, 400 },
  },
  eng = {
    { "Rough Stone", 1, 50 }, { "Copper Bar", 1, 150 }, { "Linen Cloth", 1, 100 }, { "Coarse Stone", 50, 150 },
    { "Light Leather", 30, 150 }, { "Bronze Bar", 75, 200 }, { "Wool Cloth", 100, 175 }, { "Medium Leather", 100, 175 },
    { "Silver Bar", 100, 175 }, { "Heavy Stone", 125, 200 }, { "Silk Cloth", 125, 225 }, { "Iron Bar", 150, 250 },
    { "Heavy Leather", 150, 225 }, { "Gold Bar", 150, 250 }, { "Steel Bar", 175, 260 }, { "Solid Stone", 175, 250 },
    { "Mithril Bar", 200, 300 }, { "Mageweave Cloth", 200, 275 }, { "Thick Leather", 200, 275 }, { "Elemental Fire", 225, 300 },
    { "Truesilver Bar", 230, 300 }, { "Dense Stone", 250, 325 }, { "Thorium Bar", 260, 340 }, { "Runecloth", 260, 325 },
    { "Rugged Leather", 250, 325 }, { "Fel Iron Bar", 300, 375 }, { "Knothide Leather", 300, 375 }, { "Adamantite Bar", 325, 375 },
    { "Primal Fire", 325, 375 }, { "Primal Earth", 325, 375 }, { "Primal Mana", 340, 375 }, { "Khorium Bar", 350, 375 },
  },
  tail = {
    { "Linen Cloth", 1, 110 }, { "Coarse Thread", 1, 125 }, { "Bleach", 1, 150 }, { "Gray Dye", 50, 125 },
    { "Light Leather", 50, 125 }, { "Wool Cloth", 75, 175 }, { "Fine Thread", 75, 225 }, { "Blue Dye", 100, 200 },
    { "Red Dye", 100, 200 }, { "Medium Leather", 100, 175 }, { "Silk Cloth", 125, 225 }, { "Silken Thread", 125, 250 },
    { "Spider's Silk", 150, 250 }, { "Heavy Leather", 150, 200 }, { "Mageweave Cloth", 175, 285 }, { "Black Dye", 175, 250 },
    { "Thick Spider's Silk", 190, 270 }, { "Shadow Silk", 200, 275 }, { "Heavy Silken Thread", 225, 285 },
    { "Runecloth", 250, 340 }, { "Rune Thread", 260, 340 }, { "Ironweb Spider Silk", 250, 325 }, { "Mooncloth", 250, 340 },
    { "Felcloth", 265, 340 }, { "Netherweave Cloth", 300, 375 }, { "Primal Mana", 340, 375 }, { "Primal Life", 340, 375 },
    { "Netherweb Spider Silk", 340, 375 },
  },
  lw = {
    { "Ruined Leather Scraps", 1, 50 }, { "Light Leather", 1, 125 }, { "Coarse Thread", 1, 150 }, { "Light Hide", 30, 100 },
    { "Salt", 35, 100 }, { "Gray Dye", 75, 150 }, { "Medium Leather", 90, 175 }, { "Medium Hide", 100, 150 },
    { "Fine Thread", 100, 225 }, { "Murloc Scale", 125, 175 }, { "Heavy Leather", 150, 225 }, { "Heavy Hide", 150, 200 },
    { "Iron Buckle", 150, 225 }, { "Silken Thread", 150, 250 }, { "Turtle Scale", 190, 260 }, { "Thick Leather", 200, 275 },
    { "Thick Hide", 225, 275 }, { "Rugged Leather", 250, 325 }, { "Rugged Hide", 250, 300 }, { "Rune Thread", 260, 340 },
    { "Worn Dragonscale", 285, 340 }, { "Black Dragonscale", 285, 340 }, { "Devilsaur Leather", 290, 340 },
    { "Knothide Leather Scraps", 300, 330 }, { "Knothide Leather", 300, 375 }, { "Fel Scales", 300, 375 },
    { "Heavy Knothide Leather", 340, 375 },
  },
  alch = {
    { "Peacebloom", 1, 90 }, { "Silverleaf", 1, 90 }, { "Empty Vial", 1, 150 }, { "Earthroot", 15, 100 },
    { "Mageroyal", 25, 125 }, { "Swiftthistle", 60, 125 }, { "Briarthorn", 70, 140 }, { "Stranglekelp", 80, 140 },
    { "Bruiseweed", 100, 170 }, { "Wild Steelbloom", 110, 180 }, { "Grave Moss", 120, 175 }, { "Kingsblood", 125, 200 },
    { "Liferoot", 150, 205 }, { "Leaded Vial", 150, 275 }, { "Fadeleaf", 160, 225 }, { "Goldthorn", 175, 230 },
    { "Khadgar's Whisker", 185, 260 }, { "Wintersbite", 190, 240 }, { "Firebloom", 200, 270 }, { "Purple Lotus", 210, 275 },
    { "Arthas' Tears", 220, 275 }, { "Elemental Water", 225, 300 }, { "Sungrass", 230, 280 }, { "Blindweed", 235, 285 },
    { "Ghost Mushroom", 245, 290 }, { "Gromsblood", 250, 300 }, { "Crystal Vial", 250, 340 }, { "Golden Sansam", 260, 310 },
    { "Dreamfoil", 270, 315 }, { "Icecap", 270, 310 }, { "Mountain Silversage", 275, 320 }, { "Plaguebloom", 285, 325 },
    { "Black Lotus", 300, 375 }, { "Felweed", 300, 350 }, { "Imbued Vial", 300, 375 }, { "Dreaming Glory", 305, 360 },
    { "Ragveil", 325, 375 }, { "Terocone", 325, 375 }, { "Netherbloom", 335, 375 }, { "Nightmare Vine", 340, 375 },
    { "Ancient Lichen", 345, 375 }, { "Mana Thistle", 350, 375 },
  },
  ench = {
    { "Strange Dust", 1, 160 }, { "Lesser Magic Essence", 1, 110 }, { "Copper Rod", 1, 50 }, { "Small Glimmering Shard", 50, 160 },
    { "Greater Magic Essence", 100, 150 }, { "Silver Rod", 100, 150 }, { "Lesser Astral Essence", 150, 200 },
    { "Soul Dust", 150, 200 }, { "Large Glimmering Shard", 150, 225 }, { "Golden Rod", 150, 200 },
    { "Greater Astral Essence", 175, 225 }, { "Vision Dust", 200, 265 }, { "Lesser Mystic Essence", 200, 245 },
    { "Small Glowing Shard", 200, 250 }, { "Truesilver Rod", 200, 250 }, { "Greater Mystic Essence", 225, 270 },
    { "Large Glowing Shard", 230, 280 }, { "Dream Dust", 250, 300 }, { "Lesser Nether Essence", 250, 300 },
    { "Small Radiant Shard", 250, 300 }, { "Greater Nether Essence", 275, 325 }, { "Large Radiant Shard", 275, 315 },
    { "Illusion Dust", 280, 350 }, { "Arcanite Rod", 285, 300 }, { "Lesser Eternal Essence", 290, 345 },
    { "Greater Eternal Essence", 300, 350 }, { "Small Brilliant Shard", 300, 340 }, { "Large Brilliant Shard", 300, 360 },
    { "Arcane Dust", 300, 375 }, { "Lesser Planar Essence", 300, 350 }, { "Fel Iron Rod", 300, 350 },
    { "Small Prismatic Shard", 325, 360 }, { "Greater Planar Essence", 340, 375 }, { "Large Prismatic Shard", 340, 375 },
    { "Adamantite Rod", 350, 375 },
  },
  fa = {
    { "Linen Cloth", 1, 80 }, { "Wool Cloth", 80, 150 }, { "Small Venom Sac", 80, 130 }, { "Large Venom Sac", 130, 180 },
    { "Silk Cloth", 150, 210 }, { "Mageweave Cloth", 210, 260 }, { "Runecloth", 260, 330 }, { "Netherweave Cloth", 330, 375 },
  },
}
