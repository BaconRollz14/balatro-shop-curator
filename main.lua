local MOD = SMODS.current_mod
local config = MOD.config or {}
MOD.config = config

config.enabled = config.enabled ~= false
config.force_shop_cards = config.force_shop_cards ~= false
config.force_vouchers = config.force_vouchers ~= false
config.force_boosters = config.force_boosters ~= false
config.force_tags = config.force_tags ~= false
-- true: every enabled Joker gets the same chance and Legendaries can show up
-- in the shop. false: the game's normal rarity odds, with Off items removed.
config.equal_joker_odds = config.equal_joker_odds ~= false
-- true: Jokers you already own can be offered again, as if you had Showman.
config.allow_duplicate_jokers = config.allow_duplicate_jokers == true
config.card_blocklist = config.card_blocklist or {}
config.voucher_blocklist = config.voucher_blocklist or {}
config.booster_blocklist = config.booster_blocklist or {}
config.tag_blocklist = config.tag_blocklist or {}
config.presets = config.presets or {}

local BLOCKLIST_KEYS = { "card_blocklist", "voucher_blocklist", "booster_blocklist", "tag_blocklist" }
local PRESET_SLOTS = 3

local ShopCurator = {
    categories = {
        "joker_common",
        "joker_uncommon",
        "joker_rare",
        "joker_legendary",
        "joker_other",
        "tarot",
        "planet",
        "spectral",
        "vouchers",
        "boosters",
        "tags"
    },
    category_index = 1,
    page = {
        joker_common = 1,
        joker_uncommon = 1,
        joker_rare = 1,
        joker_legendary = 1,
        joker_other = 1,
        tarot = 1,
        planet = 1,
        spectral = 1,
        vouchers = 1,
        boosters = 1,
        tags = 1
    },
    rows_per_column = 7,
    columns = 2,
    filter_depth = 0,
    preset_slot = 1,
    builtin_index = 1,
    pools = {},
    rows = {},
    labels = {},
    toggle_colours = {},
    description_cache = {},
    pool_defs = {
        joker_common = {
            label = "Common Jokers",
            blocklist = "card_blocklist",
            enabled_key = "force_shop_cards",
            sets = { Joker = true },
            rarity = 1
        },
        joker_uncommon = {
            label = "Uncommon Jokers",
            blocklist = "card_blocklist",
            enabled_key = "force_shop_cards",
            sets = { Joker = true },
            rarity = 2
        },
        joker_rare = {
            label = "Rare Jokers",
            blocklist = "card_blocklist",
            enabled_key = "force_shop_cards",
            sets = { Joker = true },
            rarity = 3
        },
        joker_legendary = {
            label = "Legendary Jokers",
            blocklist = "card_blocklist",
            enabled_key = "force_shop_cards",
            sets = { Joker = true },
            rarity = 4
        },
        joker_other = {
            label = "Other Jokers",
            blocklist = "card_blocklist",
            enabled_key = "force_shop_cards",
            sets = { Joker = true },
            other_rarity = true
        },
        tarot = {
            label = "Tarot Cards",
            blocklist = "card_blocklist",
            enabled_key = "force_shop_cards",
            sets = { Tarot = true }
        },
        planet = {
            label = "Planet Cards",
            blocklist = "card_blocklist",
            enabled_key = "force_shop_cards",
            sets = { Planet = true }
        },
        spectral = {
            label = "Spectral Cards",
            blocklist = "card_blocklist",
            enabled_key = "force_shop_cards",
            sets = { Spectral = true }
        },
        vouchers = {
            label = "Vouchers",
            blocklist = "voucher_blocklist",
            enabled_key = "force_vouchers",
            sets = { Voucher = true }
        },
        boosters = {
            label = "Boosters",
            blocklist = "booster_blocklist",
            enabled_key = "force_boosters",
            sets = { Booster = true }
        },
        tags = {
            label = "Skip Tags",
            blocklist = "tag_blocklist",
            enabled_key = "force_tags",
            sets = { Tag = true }
        }
    }
}

for i = 1, ShopCurator.rows_per_column * ShopCurator.columns do
    local tooltip_lines = {
        line1 = "No card in this slot.",
        line2 = "",
        line3 = "",
        line4 = ""
    }
    ShopCurator.rows[i] = {
        key = "",
        number = "",
        name = "",
        set = "",
        selected = "",
        colour = { 0, 0, 0, 1 },
        tooltip_lines = tooltip_lines,
        tooltip = {
            title = "Empty",
            text = {
                { ref_table = tooltip_lines, ref_value = "line1" },
                { ref_table = tooltip_lines, ref_value = "line2" },
                { ref_table = tooltip_lines, ref_value = "line3" },
                { ref_table = tooltip_lines, ref_value = "line4" }
            }
        }
    }
end

local function save_config()
    if SMODS and SMODS.save_mod_config then
        SMODS.save_mod_config(MOD)
    end
end

local function safe_name(center)
    if not center then
        return ""
    end

    if localize then
        local ok, localized = pcall(localize, {
            type = "name_text",
            key = center.key,
            set = center.set
        })
        if ok and localized and localized ~= "ERROR" then
            return localized
        end
    end

    return center.name or center.key or "Unknown"
end

local function truncate(str, max_len)
    str = tostring(str or "")
    if #str <= max_len then
        return str
    end
    return str:sub(1, max_len - 3) .. "..."
end

local function clean_loc_line(line)
    line = tostring(line or "")
    line = line:gsub("{.-}", "")
    line = line:gsub("#%d+#", "?")
    line = line:gsub("^%s+", ""):gsub("%s+$", "")
    return line
end

local function collect_text(node, out)
    if type(node) ~= "table" then
        return
    end
    if node.config and type(node.config.text) == "string" then
        out[#out + 1] = node.config.text
    end
    if type(node.nodes) == "table" then
        for _, child in ipairs(node.nodes) do
            collect_text(child, out)
        end
    end
    if not node.n then
        for _, child in ipairs(node) do
            collect_text(child, out)
        end
    end
end

local function add_ui_lines(lines, ui_lines)
    for _, line in ipairs(ui_lines or {}) do
        if #lines >= 4 then
            return
        end
        local parts = {}
        collect_text(line, parts)
        local text = table.concat(parts):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
        if text ~= "" then
            lines[#lines + 1] = text
        end
    end
end

-- Builds a temporary card, like the Collection screen does, so the tooltip
-- shows real numbers ("+4 Mult") instead of placeholders. The run's random
-- state is restored afterwards so opening the menu never changes a seed.
local function live_description_lines(center)
    if not (Card and G and G.P_CARDS and G.CARD_W and G.CARD_H) then
        return nil
    end

    local saved_random = G.GAME and G.GAME.pseudorandom and copy_table and copy_table(G.GAME.pseudorandom)
    local lines = {}
    local card_ok, card = pcall(Card, 0, 0, G.CARD_W, G.CARD_H, G.P_CARDS.empty, center, {
        bypass_discovery_center = true,
        bypass_discovery_ui = true
    })

    if card_ok and card then
        local ui_ok, ui = pcall(card.generate_UIBox_ability_table, card)
        if ui_ok and type(ui) == "table" then
            add_ui_lines(lines, ui.main)
            for _, box in ipairs(type(ui.multi_box) == "table" and ui.multi_box or {}) do
                add_ui_lines(lines, box)
            end
        end
        pcall(card.remove, card)
    end

    if saved_random then
        G.GAME.pseudorandom = saved_random
    end

    return #lines > 0 and lines or nil
end

-- Tags aren't cards, so their numbers ("Gain $25") come from a temporary Tag
-- object instead. Like cards, the random state and tag counter are restored.
local function live_tag_lines(center)
    if not (Tag and generate_card_ui and G and G.P_TAGS and G.P_TAGS[center.key]) then
        return nil
    end

    local saved_random = G.GAME and G.GAME.pseudorandom and copy_table and copy_table(G.GAME.pseudorandom)
    local saved_tagid = G.tagid
    local lines = {}
    local ok, tag = pcall(Tag, center.key, true)
    if ok and tag then
        local vars_ok, loc_vars = pcall(tag.get_uibox_table, tag, nil, true)
        local ui_ok, ui = pcall(generate_card_ui, center, nil, vars_ok and loc_vars or {}, "Tag", nil, nil, nil, nil, tag)
        if ui_ok and type(ui) == "table" then
            add_ui_lines(lines, ui.main)
        end
    end

    G.tagid = saved_tagid
    if saved_random then
        G.GAME.pseudorandom = saved_random
    end

    return #lines > 0 and lines or nil
end

local function description_lines(center)
    if center and center.key then
        local cached = ShopCurator.description_cache[center.key]
        if cached == nil then
            if center.set == "Tag" then
                cached = live_tag_lines(center) or false
            else
                cached = live_description_lines(center) or false
            end
            ShopCurator.description_cache[center.key] = cached
        end
        if cached then
            return cached
        end
    end

    local loc
    if G and G.localization and G.localization.descriptions and center then
        loc = G.localization.descriptions[center.set] and G.localization.descriptions[center.set][center.key]
    end
    loc = loc or center.loc_txt

    local text = loc and loc.text
    local lines = {}
    if type(text) == "table" and type(text[1]) == "table" then
        text = text[1]
    end
    if type(text) == "table" then
        for _, line in ipairs(text) do
            local cleaned = clean_loc_line(line)
            if cleaned ~= "" then
                lines[#lines + 1] = cleaned
            end
            if #lines >= 4 then
                break
            end
        end
    elseif type(text) == "string" then
        local cleaned = clean_loc_line(text)
        if cleaned ~= "" then
            lines[1] = cleaned
        end
    end

    if #lines == 0 then
        lines[1] = center.key or "No description available."
    end

    return lines
end

local function set_tooltip(row, title, lines)
    row.tooltip.title = title and title ~= "" and title or "Card"
    for i = 1, 4 do
        row.tooltip_lines["line" .. i] = lines and lines[i] or ""
    end
end

local function rarity_name(rarity)
    if rarity == 1 then
        return "Common"
    elseif rarity == 2 then
        return "Uncommon"
    elseif rarity == 3 then
        return "Rare"
    elseif rarity == 4 then
        return "Legendary"
    end
    return tostring(rarity or "")
end

local function center_matches_pool(center, def)
    if not center or not center.key or not def.sets[center.set] then
        return false
    end
    if def.rarity and center.rarity ~= def.rarity then
        return false
    end
    if def.other_rarity and (center.rarity == 1 or center.rarity == 2 or center.rarity == 3 or center.rarity == 4) then
        return false
    end
    return true
end

local function add_center(pool, seen, center, def)
    if not center_matches_pool(center, def) or seen[center.key] then
        return
    end
    seen[center.key] = true
    pool[#pool + 1] = center
end

local function build_pool(pool_name)
    if not G or not G.P_CENTERS then
        return {}
    end

    local def = ShopCurator.pool_defs[pool_name]
    local pool, seen = {}, {}

    for set in pairs(def.sets) do
        if G.P_CENTER_POOLS and G.P_CENTER_POOLS[set] then
            for _, center in ipairs(G.P_CENTER_POOLS[set]) do
                add_center(pool, seen, center, def)
            end
        end
    end

    for _, center in pairs(def.sets.Tag and G.P_TAGS or G.P_CENTERS) do
        add_center(pool, seen, center, def)
    end

    table.sort(pool, function(a, b)
        local a_set = a.set or ""
        local b_set = b.set or ""
        if a_set ~= b_set then
            return a_set < b_set
        end
        return (a.order or 9999) < (b.order or 9999)
    end)

    return pool
end

local function ensure_pool(pool_name)
    if not ShopCurator.pools[pool_name] then
        ShopCurator.pools[pool_name] = build_pool(pool_name)
    end
    return ShopCurator.pools[pool_name]
end

local function get_blocklist(pool_name)
    local def = ShopCurator.pool_defs[pool_name]
    config[def.blocklist] = config[def.blocklist] or {}
    return config[def.blocklist]
end

local function migrate_old_slots()
    local changed = false
    local obsolete = {
        "card_slots",
        "voucher_slots",
        "booster_slots",
        "card_allowlist",
        "voucher_allowlist",
        "booster_allowlist"
    }

    for _, key in ipairs(obsolete) do
        if config[key] ~= nil then
            config[key] = nil
            changed = true
        end
    end

    if changed then
        save_config()
    end
end

local function current_pool_name()
    return ShopCurator.categories[ShopCurator.category_index] or "joker_common"
end

local function max_page(pool_name)
    local pool = ensure_pool(pool_name)
    return math.max(1, math.ceil(#pool / (ShopCurator.rows_per_column * ShopCurator.columns)))
end

local function blocked_count(pool_name)
    local pool = ensure_pool(pool_name)
    local blocklist = get_blocklist(pool_name)
    local count = 0
    for _, center in ipairs(pool) do
        if blocklist[center.key] then
            count = count + 1
        end
    end
    return count
end

local function available_count(pool_name)
    local pool = ensure_pool(pool_name)
    return math.max(0, #pool - blocked_count(pool_name))
end

local function with_blocked_keys_banned(blocklist_key, callback)
    if not config.enabled or not G or not G.GAME then
        return callback()
    end

    G.GAME.banned_keys = G.GAME.banned_keys or {}
    local blocklist = config[blocklist_key] or {}
    local previous = {}
    ShopCurator.filter_depth = ShopCurator.filter_depth + 1

    for key, blocked in pairs(blocklist) do
        if blocked then
            previous[#previous + 1] = { key = key, value = G.GAME.banned_keys[key] }
            G.GAME.banned_keys[key] = true
        end
    end

    local results = { callback() }

    for _, entry in ipairs(previous) do
        G.GAME.banned_keys[entry.key] = entry.value
    end

    ShopCurator.filter_depth = math.max(0, ShopCurator.filter_depth - 1)
    return unpack(results)
end

local function center_blocklist(center)
    if not center then
        return nil
    end
    if center.set == "Joker" or center.set == "Tarot" or center.set == "Planet" or center.set == "Spectral" then
        if not config.force_shop_cards then
            return nil
        end
        return config.card_blocklist
    elseif center.set == "Voucher" then
        if not config.force_vouchers then
            return nil
        end
        return config.voucher_blocklist
    elseif center.set == "Booster" then
        if not config.force_boosters then
            return nil
        end
        return config.booster_blocklist
    elseif center.set == "Tag" then
        if not config.force_tags then
            return nil
        end
        return config.tag_blocklist
    end
    return nil
end

-- Tags live in G.P_TAGS rather than G.P_CENTERS.
local function lookup_center(key)
    return G.P_CENTERS[key] or (G.P_TAGS and G.P_TAGS[key])
end

local function is_center_blocked(center)
    local blocklist = center_blocklist(center)
    return not not (blocklist and center and blocklist[center.key])
end

local function type_uses_curator_pool(_type)
    if _type == "Joker"
        or _type == "Tarot"
        or _type == "Planet"
        or _type == "Spectral"
        or _type == "Tarot_Planet"
        or _type == "Consumeables" then
        return config.force_shop_cards
    end
    if _type == "Voucher" then
        return config.force_vouchers
    end
    if _type == "Booster" then
        return config.force_boosters
    end
    if _type == "Tag" then
        return config.force_tags
    end
    return false
end

local function center_matches_create_type(center, _type)
    if not center or not center.key then
        return false
    end
    if _type == "Tarot_Planet" then
        return center.set == "Tarot" or center.set == "Planet"
    elseif _type == "Consumeables" then
        return center.set == "Tarot" or center.set == "Planet" or center.set == "Spectral"
    end
    return center.set == _type
end

local old_get_current_pool

-- Rarities that can normally appear in the shop (weight above zero), plus
-- Legendary, which the base game keeps out of the shop. Steamodded's Joker
-- rarity list never contains Legendary, so it is always added by hand.
-- Rarity keys are passed as strings because Steamodded reads a number as a
-- random roll (any whole number becomes Rare).
local VANILLA_RARITY_NUMBERS = { Common = 1, Uncommon = 2, Rare = 3, Legendary = 4 }

local function shop_joker_rarities()
    local rarities = {}
    local joker_type = SMODS and SMODS.ObjectTypes and SMODS.ObjectTypes.Joker
    local rarity_defs = joker_type and joker_type.rarities

    if type(rarity_defs) == "table" then
        for _, rarity in ipairs(rarity_defs) do
            local weight = rarity.weight or 0
            local smods_rarity = SMODS.Rarities and SMODS.Rarities[rarity.key]
            if smods_rarity and type(smods_rarity.get_weight) == "function" then
                local ok, adjusted = pcall(smods_rarity.get_weight, smods_rarity, weight, joker_type)
                if ok and type(adjusted) == "number" then
                    weight = adjusted
                end
            end
            local mod = G and G.GAME and G.GAME[tostring(rarity.key):lower() .. "_mod"] or 1
            if rarity.key and rarity.key ~= "Legendary" and weight * mod > 0 then
                rarities[#rarities + 1] = rarity.key
            end
        end
    end

    if #rarities == 0 then
        rarities = { "Common", "Uncommon", "Rare" }
    end
    rarities[#rarities + 1] = "Legendary"

    return rarities
end

-- The game puts a stand-in card (plain Joker) into an empty rarity pool.
-- Checking the rarity keeps that stand-in out of the combined pool.
local function center_has_rarity(center, rarity)
    return center.rarity == rarity or center.rarity == VANILLA_RARITY_NUMBERS[rarity]
end

local function unblocked_pool_entries(pool)
    local available = {}
    for _, key in ipairs(pool or {}) do
        local center = G and G.P_CENTERS and G.P_CENTERS[key]
        if key ~= "UNAVAILABLE" and center and not is_center_blocked(center) then
            available[#available + 1] = key
        end
    end
    return available
end

-- Every enabled shop Joker in one pool, so each card has the same chance
-- regardless of rarity. Entries are copied because the game reuses the
-- pool table between calls.
local function flat_joker_pool(include_legendary)
    local pool, seen = {}, {}
    if not G or not G.P_CENTERS then
        return pool
    end

    for _, rarity in ipairs(shop_joker_rarities()) do
        if rarity == "Legendary" and not include_legendary then
            break
        end
        local rarity_pool = old_get_current_pool("Joker", rarity, rarity == "Legendary", "shopcurator_flat")
        for _, key in ipairs(unblocked_pool_entries(rarity_pool)) do
            if not seen[key] and center_has_rarity(G.P_CENTERS[key], rarity) then
                seen[key] = true
                pool[#pool + 1] = key
            end
        end
    end

    return pool
end

local function build_available_fallback_pool(_type)
    local fallback = {}
    if not G or not G.P_CENTERS then
        return fallback
    end

    local seen = {}
    if _type == "Joker" then
        -- Original odds keep Legendaries out when a rarity runs dry, unless
        -- Legendaries are all that's left on (e.g. the Legendary Party preset).
        fallback = flat_joker_pool(config.equal_joker_odds)
        if #fallback == 0 then
            fallback = flat_joker_pool(true)
        end
    else
        local pool = old_get_current_pool(_type, nil, nil, "shopcurator_fallback")
        for _, key in ipairs(pool) do
            local center = lookup_center(key)
            if key ~= "UNAVAILABLE" and center and not seen[key] and not is_center_blocked(center) then
                seen[key] = true
                fallback[#fallback + 1] = key
            end
        end
    end

    return fallback
end

old_get_current_pool = get_current_pool
function get_current_pool(_type, _rarity, _legendary, _append)
    if config.enabled
        and ShopCurator.filter_depth > 0
        and config.force_shop_cards
        and config.equal_joker_odds
        and _type == "Joker"
        and not _rarity
        and not _legendary then
        local flat_pool = flat_joker_pool(true)
        if #flat_pool > 0 then
            return flat_pool, "Joker_shopcurator_flat" .. (_append or "")
        end
    end

    local pool, pool_key = old_get_current_pool(_type, _rarity, _legendary, _append)
    if not config.enabled or ShopCurator.filter_depth == 0 or not type_uses_curator_pool(_type) then
        return pool, pool_key
    end

    local available, unfiltered_available = 0, {}
    for i, key in ipairs(pool) do
        if key ~= "UNAVAILABLE" then
            unfiltered_available[#unfiltered_available + 1] = key
        end
        local center = lookup_center(key)
        if center and is_center_blocked(center) then
            pool[i] = "UNAVAILABLE"
        elseif key ~= "UNAVAILABLE" then
            available = available + 1
        end
    end

    if available > 0 then
        return pool, pool_key
    end

    local fallback = build_available_fallback_pool(_type)
    if #fallback > 0 then
        return fallback, pool_key .. "_shopcurator"
    end

    if #unfiltered_available > 0 then
        return unfiltered_available, pool_key .. "_shopcurator_last_resort"
    end

    return pool, pool_key
end

local function set_colour(target, source)
    for i = 1, 4 do
        target[i] = source and source[i] or 1
    end
end

local function state_colour(is_on, active)
    if active == false then
        return G.C.UI.BACKGROUND_INACTIVE
    end
    return is_on and G.C.GREEN or G.C.RED
end

local function toggle_colour(key)
    ShopCurator.toggle_colours[key] = ShopCurator.toggle_colours[key] or { 0, 0, 0, 1 }
    return ShopCurator.toggle_colours[key]
end

local function sync_toggles()
    ShopCurator.labels.enabled = config.enabled and "Enabled" or "Disabled"
    ShopCurator.labels.force_shop_cards = config.force_shop_cards and "On" or "Off"
    ShopCurator.labels.force_vouchers = config.force_vouchers and "On" or "Off"
    ShopCurator.labels.force_boosters = config.force_boosters and "On" or "Off"
    ShopCurator.labels.force_tags = config.force_tags and "On" or "Off"
    ShopCurator.labels.allow_duplicate_jokers = config.allow_duplicate_jokers and "On" or "Off"

    set_colour(toggle_colour("enabled"), state_colour(config.enabled))
    for _, key in ipairs({ "force_shop_cards", "force_vouchers", "force_boosters", "force_tags", "allow_duplicate_jokers" }) do
        set_colour(toggle_colour(key), state_colour(config[key], config.enabled))
    end

    -- Both odds modes are valid choices, so they get their own colours
    -- instead of green/red, and go grey when the setting isn't in use.
    ShopCurator.labels.equal_joker_odds = config.equal_joker_odds and "Balanced" or "Original"
    local odds_active = config.enabled and config.force_shop_cards
    set_colour(toggle_colour("equal_joker_odds"),
        not odds_active and G.C.UI.BACKGROUND_INACTIVE
        or config.equal_joker_odds and G.C.PURPLE
        or G.C.BLUE)
end

local function preset_key(slot)
    return "slot" .. tostring(slot)
end

local function preset_off_count(preset)
    local count = 0
    for _, blocklist_key in ipairs(BLOCKLIST_KEYS) do
        for _, blocked in pairs(preset[blocklist_key] or {}) do
            if blocked then
                count = count + 1
            end
        end
    end
    return count
end

-- Ready-made presets. Each one decides, card by card, what to turn off, so
-- they are built from the current card lists when loaded and can't be saved
-- over. Base-game cards are listed by key; modded Jokers are picked up
-- through Steamodded's attribute tags where the installed version has them.
local function key_set(...)
    local set = {}
    for _, list in ipairs({ ... }) do
        for _, key in ipairs(list) do
            set[key] = true
        end
    end
    return set
end

-- Steamodded stores attribute tags on each card as center.attributes, and
-- some tags have aliases (other tags that count as the same thing).
local function has_any_attribute(center, attributes)
    local tags = center and center.attributes
    if type(tags) ~= "table" then
        return false
    end
    local defs = SMODS and SMODS.Attributes or {}
    for _, attribute in ipairs(attributes or {}) do
        if tags[attribute] then
            return true
        end
        local def = defs[attribute]
        for _, alias in ipairs(def and def.alias or {}) do
            if tags[alias] then
                return true
            end
        end
    end
    return false
end

local function is_joker_pool(pool_name)
    return pool_name:sub(1, 6) == "joker_"
end

local function block_nothing()
    return false
end

local function block_pools(pool_names)
    local set = key_set(pool_names)
    return function(_, pool_name)
        return set[pool_name] == true
    end
end

local function block_keys(...)
    local set = key_set(...)
    return function(center)
        return set[center.key] == true
    end
end

local function only_jokers(keys, attributes)
    local set = key_set(keys)
    return function(center, pool_name)
        return is_joker_pool(pool_name) and not set[center.key] and not has_any_attribute(center, attributes)
    end
end

local ECONOMY_JOKERS = {
    "j_credit_card", "j_chaos", "j_delayed_grat", "j_business", "j_egg",
    "j_faceless", "j_todo_list", "j_cloud_9", "j_rocket", "j_gift",
    "j_reserved_parking", "j_mail", "j_to_the_moon", "j_golden",
    "j_trading", "j_ticket", "j_rough_gem", "j_matador", "j_satellite", "j_astronomer"
}

local MULT_JOKERS = {
    "j_joker", "j_greedy_joker", "j_lusty_joker", "j_wrathful_joker", "j_gluttenous_joker",
    "j_jolly", "j_zany", "j_crazy", "j_mad", "j_droll",
    "j_half", "j_ceremonial", "j_mystic_summit", "j_misprint", "j_raised_fist",
    "j_fibonacci", "j_abstract", "j_gros_michel", "j_even_steven", "j_scholar", "j_supernova",
    "j_ride_the_bus", "j_green_joker", "j_red_card", "j_erosion", "j_fortune_teller",
    "j_flash", "j_popcorn", "j_trousers", "j_walkie_talkie", "j_smiley",
    "j_swashbuckler", "j_onyx_agate", "j_shoot_the_moon", "j_bootstraps",
    "j_stencil", "j_loyalty_card", "j_steel_joker", "j_blackboard", "j_constellation",
    "j_cavendish", "j_card_sharp", "j_madness", "j_vampire", "j_hologram",
    "j_baron", "j_obelisk", "j_photograph", "j_lucky_cat", "j_baseball",
    "j_ancient", "j_ramen", "j_campfire", "j_acrobat", "j_throwback",
    "j_bloodstone", "j_glass", "j_flower_pot", "j_idol", "j_seeing_double",
    "j_hit_the_road", "j_duo", "j_trio", "j_family", "j_order", "j_tribe",
    "j_drivers_license", "j_caino", "j_triboulet", "j_yorick"
}

local CHIP_JOKERS = {
    "j_sly", "j_wily", "j_clever", "j_devious", "j_crafty",
    "j_banner", "j_scary_face", "j_odd_todd", "j_scholar", "j_runner",
    "j_ice_cream", "j_blue_joker", "j_hiker", "j_square", "j_stone",
    "j_bull", "j_walkie_talkie", "j_castle", "j_arrowhead", "j_wee",
    "j_stuntman"
}

local COPY_JOKERS = {
    "j_blueprint", "j_brainstorm", "j_ring_master", "j_invisible", "j_dna", "j_perkeo",
    "j_mime", "j_dusk", "j_hack", "j_selzer", "j_sock_and_buskin", "j_hanging_chad"
}

-- A judgement call: Jokers and vouchers that tier lists usually rank lowest.
-- Voucher upgrades are listed with their base so neither is left stranded.
local WEAK_JOKERS = {
    "j_credit_card", "j_juggler", "j_drunkard", "j_troubadour", "j_ticket",
    "j_faceless", "j_hallucination", "j_superposition", "j_seance", "j_matador",
    "j_merry_andy", "j_8_ball", "j_mail"
}

local WEAK_VOUCHERS = {
    "v_magic_trick", "v_illusion", "v_tarot_merchant", "v_tarot_tycoon"
}

local RISKY_SPECTRALS = {
    "c_familiar", "c_grim", "c_incantation", "c_wraith", "c_ouija",
    "c_ectoplasm", "c_immolate", "c_ankh", "c_hex"
}

-- Naneinf: the cards and Tags that score-overflow ("naneinf") runs lean on.
-- Copiers and retriggers, scaling xMult, Steel/Glass/Lucky/Red Seal card
-- tricks, planet levelling, Negative/Polychrome sources and money to reroll.
-- Planets, boosters and every voucher but four stay on. A judgement call.
local NANEINF_KEEP = key_set({
    -- Jokers
    "j_blueprint", "j_brainstorm", "j_baron", "j_mime", "j_perkeo", "j_triboulet",
    "j_yorick", "j_caino", "j_chicot", "j_hologram", "j_constellation", "j_cavendish",
    "j_gros_michel", "j_campfire", "j_glass", "j_steel_joker", "j_hack", "j_dusk",
    "j_sock_and_buskin", "j_hanging_chad", "j_photograph", "j_selzer", "j_baseball",
    "j_obelisk", "j_madness", "j_vampire", "j_lucky_cat", "j_card_sharp",
    "j_drivers_license", "j_ancient", "j_bloodstone", "j_idol", "j_throwback",
    "j_invisible", "j_dna", "j_ring_master", "j_shoot_the_moon", "j_burnt", "j_space",
    "j_astronomer", "j_oops", "j_acrobat", "j_stencil", "j_family", "j_diet_cola",
    "j_cartomancer", "j_certificate", "j_midas_mask", "j_mr_bones",
    -- Tarot
    "c_fool", "c_magician", "c_high_priestess", "c_emperor", "c_chariot", "c_justice",
    "c_hermit", "c_wheel_of_fortune", "c_strength", "c_hanged_man", "c_death",
    "c_temperance", "c_judgement",
    -- Spectral (The Soul and Black Hole are never blocked)
    "c_cryptid", "c_deja_vu", "c_ectoplasm", "c_aura", "c_ankh", "c_trance", "c_medium",
    "c_immolate", "c_hex", "c_wraith", "c_soul", "c_black_hole",
    -- Tags
    "tag_negative", "tag_polychrome", "tag_rare", "tag_double", "tag_ethereal",
    "tag_charm", "tag_meteor", "tag_voucher", "tag_investment", "tag_economy",
    "tag_coupon", "tag_d_six", "tag_orbital", "tag_buffoon", "tag_standard"
})

local NANEINF_OFF_VOUCHERS = key_set({ "v_hieroglyph", "v_petroglyph", "v_magic_trick", "v_illusion" })

local NANEINF_CURATED = key_set({ "tarot", "spectral", "tags" })

local function naneinf_blocks(center, pool_name)
    if pool_name == "vouchers" then
        return NANEINF_OFF_VOUCHERS[center.key] == true
    end
    if is_joker_pool(pool_name) or NANEINF_CURATED[pool_name] then
        return not NANEINF_KEEP[center.key]
    end
    return false
end

local BUILTIN_PRESETS = {
    { label = "Everything On", blocks = block_nothing },
    { label = "No Commons", blocks = block_pools({ "joker_common" }) },
    { label = "Rare & Legendary", blocks = block_pools({ "joker_common", "joker_uncommon" }) },
    { label = "Legendary Party", blocks = block_pools({ "joker_common", "joker_uncommon", "joker_rare" }) },
    { label = "Best Only", blocks = block_keys(WEAK_JOKERS, WEAK_VOUCHERS) },
    { label = "Money Maker", blocks = only_jokers(ECONOMY_JOKERS, { "economy" }) },
    { label = "Mult Mayhem", blocks = only_jokers(MULT_JOKERS, { "mult", "xmult" }) },
    { label = "Chip Stacker", blocks = only_jokers(CHIP_JOKERS, { "chips", "xchips" }) },
    { label = "Showman's Circus", blocks = only_jokers(COPY_JOKERS, { "copying", "retrigger" }) },
    { label = "Safe Spectrals", blocks = block_keys(RISKY_SPECTRALS) },
    { label = "Naneinf", blocks = naneinf_blocks },
    {
        label = "Mega Packs Only",
        blocks = function(center, pool_name)
            return pool_name == "boosters"
                and (center.key:find("_normal_", 1, true) ~= nil or has_any_attribute(center, { "normal" }))
        end
    },
    {
        label = "Buffoon Bonanza",
        blocks = function(center, pool_name)
            return pool_name == "boosters"
                and center.kind ~= "Buffoon"
                and not center.key:find("buffoon", 1, true)
        end
    },
    {
        label = "Vanilla Only",
        -- A base-game card that another mod has adjusted still counts as
        -- vanilla: Steamodded gives it a mod but no original_mod.
        blocks = function(center)
            return center.original_mod ~= nil
                or (center.mod ~= nil and not center.taken_ownership)
        end
    }
}

local function builtin_blocklists(def)
    local lists = {}
    for _, blocklist_key in ipairs(BLOCKLIST_KEYS) do
        lists[blocklist_key] = {}
    end
    for _, pool_name in ipairs(ShopCurator.categories) do
        local blocklist_key = ShopCurator.pool_defs[pool_name].blocklist
        for _, center in ipairs(ensure_pool(pool_name)) do
            if def.blocks(center, pool_name) then
                lists[blocklist_key][center.key] = true
            end
        end
    end
    return lists
end

local function sync_preset_label()
    local slot = ShopCurator.preset_slot
    local preset = config.presets[preset_key(slot)]
    if preset then
        ShopCurator.labels.preset = "Slot " .. slot .. ": " .. preset_off_count(preset) .. " off"
    else
        ShopCurator.labels.preset = "Slot " .. slot .. ": empty"
    end
    local builtin = BUILTIN_PRESETS[ShopCurator.builtin_index] or BUILTIN_PRESETS[1]
    ShopCurator.labels.builtin = builtin.label
end

local function copy_blocklist(source)
    local copy = {}
    for key, blocked in pairs(source or {}) do
        if blocked then
            copy[key] = true
        end
    end
    return copy
end

local function refresh_rows()
    local pool_name = current_pool_name()
    local def = ShopCurator.pool_defs[pool_name]
    local pool = ensure_pool(pool_name)
    local page = math.min(ShopCurator.page[pool_name] or 1, max_page(pool_name))
    local group_active = config.enabled and config[def.enabled_key]
    ShopCurator.page[pool_name] = page

    ShopCurator.labels.category = def.label
    ShopCurator.labels.page = page .. "/" .. max_page(pool_name)
    ShopCurator.labels.selected = tostring(available_count(pool_name)) .. "/" .. tostring(#pool) .. " available"

    local start_index = (page - 1) * ShopCurator.rows_per_column * ShopCurator.columns
    for i = 1, ShopCurator.rows_per_column * ShopCurator.columns do
        local center = pool[start_index + i]
        local row = ShopCurator.rows[i]
        if center then
            local blocklist = get_blocklist(pool_name)
            local is_on = not blocklist[center.key]
            row.key = center.key
            row.number = tostring(start_index + i)
            row.name = truncate(safe_name(center), 22)
            if center.set == "Joker" then
                row.set = rarity_name(center.rarity)
            elseif center.set == "Tag" then
                row.set = center.min_ante and ("Ante " .. center.min_ante .. "+") or "Tag"
            else
                row.set = center.set or ""
            end
            row.selected = is_on and "On" or "Off"
            set_colour(row.colour, state_colour(is_on, group_active and true or false))
            set_tooltip(row, safe_name(center), description_lines(center))
        else
            row.key = ""
            row.number = ""
            row.name = ""
            row.set = ""
            row.selected = ""
            set_colour(row.colour, G.C.UI.BACKGROUND_INACTIVE)
            set_tooltip(row, "Empty", { "No card in this slot." })
        end
    end

    sync_toggles()
    sync_preset_label()
end

G.FUNCS.shopcurator_toggle = function(e)
    local key = e.config.config_key
    config[key] = not config[key]
    refresh_rows()
    save_config()
end

G.FUNCS.shopcurator_category = function(e)
    ShopCurator.category_index = ((ShopCurator.category_index + e.config.step - 1) % #ShopCurator.categories) + 1
    refresh_rows()
end

G.FUNCS.shopcurator_page = function(e)
    local pool_name = current_pool_name()
    local pages = max_page(pool_name)
    ShopCurator.page[pool_name] = ((ShopCurator.page[pool_name] + e.config.step - 1) % pages) + 1
    refresh_rows()
end

G.FUNCS.shopcurator_toggle_item = function(e)
    local row = ShopCurator.rows[e.config.row]
    if not row or row.key == "" then
        return
    end

    local pool_name = current_pool_name()
    local blocklist = get_blocklist(pool_name)
    blocklist[row.key] = not blocklist[row.key] or nil
    refresh_rows()
    save_config()
end

G.FUNCS.shopcurator_bulk = function(e)
    local pool_name = current_pool_name()
    local pool = ensure_pool(pool_name)
    local blocklist = get_blocklist(pool_name)

    for _, center in ipairs(pool) do
        if e.config.available then
            blocklist[center.key] = nil
        else
            blocklist[center.key] = true
        end
    end

    refresh_rows()
    save_config()
end

G.FUNCS.shopcurator_preset_slot = function(e)
    ShopCurator.preset_slot = ((ShopCurator.preset_slot + e.config.step - 1) % PRESET_SLOTS) + 1
    sync_preset_label()
end

G.FUNCS.shopcurator_preset_save = function(e)
    local preset = {}
    for _, blocklist_key in ipairs(BLOCKLIST_KEYS) do
        preset[blocklist_key] = copy_blocklist(config[blocklist_key])
    end
    config.presets[preset_key(ShopCurator.preset_slot)] = preset
    sync_preset_label()
    save_config()
end

-- Loading a preset can change cards in any category, often none of them on
-- the page being viewed. So after loading, jump to the first card that
-- changed and say how many changed, so the result is visible.
-- Loading a preset can change cards in any category, often none of them on
-- the page being viewed. So after loading, jump to a card the preset has
-- Off (one it just turned Off if there is one) and say how many are Off.
local function apply_blocklists(lists, name)
    local before = {}
    for _, blocklist_key in ipairs(BLOCKLIST_KEYS) do
        before[blocklist_key] = config[blocklist_key] or {}
        -- Presets saved before a category existed keep its current choices.
        config[blocklist_key] = copy_blocklist(lists[blocklist_key] or before[blocklist_key])
    end

    local per_page = ShopCurator.rows_per_column * ShopCurator.columns
    local total_off, changed = 0, 0
    local newly_off, any_off
    for category_index, pool_name in ipairs(ShopCurator.categories) do
        local blocklist_key = ShopCurator.pool_defs[pool_name].blocklist
        for i, center in ipairs(ensure_pool(pool_name)) do
            local was_off = before[blocklist_key][center.key] and true or false
            local is_off = config[blocklist_key][center.key] and true or false
            if was_off ~= is_off then
                changed = changed + 1
            end
            if is_off then
                total_off = total_off + 1
                any_off = any_off or { category_index, i }
                if not was_off then
                    newly_off = newly_off or { category_index, i }
                end
            end
        end
    end

    -- A page of On cards looks the same whatever was loaded, so show an Off
    -- card even when the preset was already active.
    local target = newly_off or any_off
    if target then
        ShopCurator.category_index = target[1]
        ShopCurator.page[ShopCurator.categories[target[1]]] = math.ceil(target[2] / per_page)
    end

    local summary = total_off == 0 and "everything on" or (total_off .. " off")
    ShopCurator.labels.status = name .. ": " .. summary .. (changed == 0 and " (already active)" or "")

    refresh_rows()
    save_config()
end

G.FUNCS.shopcurator_preset_load = function(e)
    local preset = config.presets[preset_key(ShopCurator.preset_slot)]
    if preset then
        apply_blocklists(preset, "Slot " .. ShopCurator.preset_slot)
    end
end

G.FUNCS.shopcurator_builtin_select = function(e)
    ShopCurator.builtin_index = ((ShopCurator.builtin_index + e.config.step - 1) % #BUILTIN_PRESETS) + 1
    sync_preset_label()
end

G.FUNCS.shopcurator_builtin_load = function(e)
    local def = BUILTIN_PRESETS[ShopCurator.builtin_index]
    if def then
        apply_blocklists(builtin_blocklists(def), def.label)
    end
end

local function text_node(text, scale, colour)
    return {
        n = G.UIT.T,
        config = {
            text = text,
            scale = scale or 0.32,
            colour = colour or G.C.UI.TEXT_LIGHT
        }
    }
end

local function ref_text_node(ref_table, ref_value, scale, colour)
    return {
        n = G.UIT.T,
        config = {
            ref_table = ref_table,
            ref_value = ref_value,
            scale = scale or 0.32,
            colour = colour or G.C.UI.TEXT_LIGHT
        }
    }
end

local function button_node(label, button, extra, width)
    local cfg = {
        align = "cm",
        padding = 0.035,
        minw = width or 0.8,
        minh = 0.3,
        r = 0.08,
        hover = true,
        shadow = true,
        colour = G.C.RED,
        button = button
    }
    for k, v in pairs(extra or {}) do
        cfg[k] = v
    end

    return {
        n = G.UIT.C,
        config = cfg,
        nodes = { text_node(label, 0.24) }
    }
end

local function toggle_inline(label, key, tooltip)
    return {
        n = G.UIT.C,
        config = { align = "cm", padding = 0.04 },
        nodes = {
            {
                n = G.UIT.C,
                config = { align = "cm", padding = 0.03 },
                nodes = { text_node(label, 0.26) }
            },
            {
                n = G.UIT.C,
                config = {
                    align = "cm",
                    minw = 0.95,
                    minh = 0.29,
                    padding = 0.03,
                    r = 0.08,
                    hover = true,
                    shadow = true,
                    colour = toggle_colour(key),
                    button = "shopcurator_toggle",
                    config_key = key,
                    tooltip = tooltip
                },
                nodes = { ref_text_node(ShopCurator.labels, key, 0.24) }
            }
        }
    }
end

local ODDS_TOOLTIP = {
    title = "Joker odds",
    text = {
        "Balanced: every enabled Joker has the same",
        "chance, and Legendaries can appear in the shop.",
        "Original: the game's normal rarity odds,",
        "with your Off Jokers removed."
    }
}

local DUPLICATES_TOOLTIP = {
    title = "Duplicate Jokers",
    text = {
        "On: Jokers you already own can show up",
        "again, as if you always had Showman.",
        "Off: the game's normal rule (no repeats)."
    }
}

-- The odds switch sits on the Jokers row, with its own colours
-- (purple/blue) so it stands out from the On/Off buttons.
local function odds_inline()
    return {
        n = G.UIT.C,
        config = { align = "cm", padding = 0.04 },
        nodes = {
            {
                n = G.UIT.C,
                config = { align = "cm", padding = 0.03 },
                nodes = { text_node("Joker odds", 0.28, G.C.ORANGE) }
            },
            {
                n = G.UIT.C,
                config = {
                    align = "cm",
                    minw = 1.5,
                    minh = 0.3,
                    padding = 0.04,
                    r = 0.1,
                    hover = true,
                    shadow = true,
                    colour = toggle_colour("equal_joker_odds"),
                    button = "shopcurator_toggle",
                    config_key = "equal_joker_odds",
                    tooltip = ODDS_TOOLTIP
                },
                nodes = { ref_text_node(ShopCurator.labels, "equal_joker_odds", 0.27) }
            }
        }
    }
end

-- Everything in the menu is sized in the units below and then enlarged by
-- UI_SCALE in one pass, so the whole menu can be resized from one number.
local UI_SCALE = 1.3
local SCALED_KEYS = { "minw", "minh", "maxw", "maxh", "w", "h", "padding", "r", "scale" }

local function scale_ui(node, factor)
    if type(node) ~= "table" then
        return node
    end
    local cfg = node.config
    if type(cfg) == "table" then
        for _, key in ipairs(SCALED_KEYS) do
            if type(cfg[key]) == "number" then
                cfg[key] = cfg[key] * factor
            end
        end
    end
    for _, child in ipairs(node.nodes or {}) do
        scale_ui(child, factor)
    end
    return node
end

local function item_row(i)
    local row = ShopCurator.rows[i]
    return {
        n = G.UIT.R,
        config = { align = "cm", padding = 0.008 },
        nodes = {
            {
                n = G.UIT.C,
                config = { align = "cr", minw = 0.42, padding = 0.02 },
                nodes = { ref_text_node(row, "number", 0.26, G.C.UI.TEXT_INACTIVE) }
            },
            {
                n = G.UIT.C,
                config = {
                    align = "cm",
                    minw = 0.75,
                    minh = 0.31,
                    padding = 0.03,
                    r = 0.08,
                    hover = true,
                    shadow = true,
                    colour = row.colour,
                    button = "shopcurator_toggle_item",
                    row = i,
                    tooltip = row.tooltip
                },
                nodes = { ref_text_node(row, "selected", 0.28) }
            },
            {
                n = G.UIT.C,
                config = {
                    align = "cm",
                    minw = 1.0,
                    minh = 0.31,
                    padding = 0.03,
                    r = 0.05,
                    colour = G.C.UI.BACKGROUND_INACTIVE,
                    tooltip = row.tooltip
                },
                nodes = { ref_text_node(row, "set", 0.25, G.C.UI.TEXT_LIGHT) }
            },
            {
                n = G.UIT.C,
                config = {
                    align = "cl",
                    minw = 2.95,
                    minh = 0.31,
                    padding = 0.03,
                    r = 0.05,
                    colour = G.C.WHITE,
                    tooltip = row.tooltip
                },
                nodes = { ref_text_node(row, "name", 0.29, G.C.UI.TEXT_DARK) }
            }
        }
    }
end

local function list_column(column)
    local rows = {}
    local start_index = (column - 1) * ShopCurator.rows_per_column
    for i = 1, ShopCurator.rows_per_column do
        rows[#rows + 1] = item_row(start_index + i)
    end
    return {
        n = G.UIT.C,
        config = { align = "tm", padding = 0.03 },
        nodes = rows
    }
end

local function list_columns()
    return {
        n = G.UIT.R,
        config = { align = "tm", padding = 0.04 },
        nodes = {
            list_column(1),
            list_column(2)
        }
    }
end

local function curated_card_type(_type)
    return _type == "Joker"
        or _type == "Tarot"
        or _type == "Planet"
        or _type == "Spectral"
        or _type == "Tarot_Planet"
        or _type == "Consumeables"
end

-- Shop slots and pack contents, plus the Joker and consumable areas so that
-- cards that create random cards mid-run (Judgment, Riff-raff, The Emperor,
-- Purple Seal, Wraith, The Soul and so on) respect the Off list too. Cards
-- made with a fixed key are left alone because they skip the pool entirely.
local function curated_card_area(area)
    if not area then
        return false
    end
    return area == G.shop_jokers
        or area == G.pack_cards
        or area == G.jokers
        or area == G.consumeables
end

MOD.config_tab = function()
    migrate_old_slots()
    ShopCurator.pools = {}
    ShopCurator.description_cache = {}
    for _, pool_name in ipairs(ShopCurator.categories) do
        ensure_pool(pool_name)
    end
    ShopCurator.labels.status = ""
    refresh_rows()

    return scale_ui({
        n = G.UIT.ROOT,
        config = {
            align = "cm",
            padding = 0.1,
            r = 0.1,
            colour = G.C.BLACK,
            minw = 10.8
        },
        nodes = {
            {
                n = G.UIT.C,
                config = { align = "tm", padding = 0.05, minw = 10.6 },
                nodes = {
                    {
                        n = G.UIT.R,
                        config = { align = "cm", padding = 0.02 },
                        nodes = {
                            toggle_inline("Mod", "enabled"),
                            toggle_inline("Shop cards", "force_shop_cards"),
                            toggle_inline("Vouchers", "force_vouchers"),
                            toggle_inline("Boosters", "force_boosters"),
                            toggle_inline("Tags", "force_tags")
                        }
                    },
                    {
                        n = G.UIT.R,
                        config = { align = "cm", padding = 0.01 },
                        nodes = {
                            odds_inline(),
                            { n = G.UIT.B, config = { w = 0.3, h = 0.1 } },
                            toggle_inline("Duplicate Jokers", "allow_duplicate_jokers", DUPLICATES_TOOLTIP)
                        }
                    },
                    {
                        n = G.UIT.R,
                        config = { align = "cm", padding = 0.03 },
                        nodes = {
                            text_node("Category", 0.22, G.C.UI.TEXT_INACTIVE),
                            { n = G.UIT.B, config = { w = 0.08, h = 0.1 } },
                            button_node("<", "shopcurator_category", { step = -1 }, 0.45),
                            {
                                n = G.UIT.C,
                                config = { align = "cm", minw = 3.2 },
                                nodes = { ref_text_node(ShopCurator.labels, "category", 0.32, G.C.ORANGE) }
                            },
                            button_node(">", "shopcurator_category", { step = 1 }, 0.45),
                            { n = G.UIT.B, config = { w = 0.25, h = 0.1 } },
                            text_node("Page", 0.22, G.C.UI.TEXT_INACTIVE),
                            { n = G.UIT.B, config = { w = 0.08, h = 0.1 } },
                            button_node("<", "shopcurator_page", { step = -1 }, 0.45),
                            {
                                n = G.UIT.C,
                                config = { align = "cm", minw = 0.9 },
                                nodes = { ref_text_node(ShopCurator.labels, "page", 0.28) }
                            },
                            button_node(">", "shopcurator_page", { step = 1 }, 0.45),
                            {
                                n = G.UIT.C,
                                config = { align = "cm", minw = 2.0 },
                                nodes = { ref_text_node(ShopCurator.labels, "selected", 0.24, G.C.UI.TEXT_INACTIVE) }
                            }
                        }
                    },
                    {
                        n = G.UIT.R,
                        config = { align = "cm", padding = 0.03 },
                        nodes = {
                            button_node("All On", "shopcurator_bulk", { available = true, colour = G.C.GREEN }, 1.05),
                            { n = G.UIT.B, config = { w = 0.12, h = 0.1 } },
                            button_node("All Off", "shopcurator_bulk", { available = false }, 1.05),
                            { n = G.UIT.B, config = { w = 0.6, h = 0.1 } },
                            text_node("My presets", 0.22, G.C.UI.TEXT_INACTIVE),
                            { n = G.UIT.B, config = { w = 0.08, h = 0.1 } },
                            button_node("<", "shopcurator_preset_slot", { step = -1 }, 0.45),
                            {
                                n = G.UIT.C,
                                config = { align = "cm", minw = 2.6 },
                                nodes = { ref_text_node(ShopCurator.labels, "preset", 0.24) }
                            },
                            button_node(">", "shopcurator_preset_slot", { step = 1 }, 0.45),
                            { n = G.UIT.B, config = { w = 0.12, h = 0.1 } },
                            button_node("Save", "shopcurator_preset_save", { colour = G.C.BLUE }, 0.8),
                            { n = G.UIT.B, config = { w = 0.08, h = 0.1 } },
                            button_node("Load", "shopcurator_preset_load", { colour = G.C.BLUE }, 0.8)
                        }
                    },
                    {
                        n = G.UIT.R,
                        config = { align = "cm", padding = 0.03 },
                        nodes = {
                            text_node("Ready-made", 0.22, G.C.UI.TEXT_INACTIVE),
                            { n = G.UIT.B, config = { w = 0.08, h = 0.1 } },
                            button_node("<", "shopcurator_builtin_select", { step = -1 }, 0.45),
                            {
                                n = G.UIT.C,
                                config = { align = "cm", minw = 2.6 },
                                nodes = { ref_text_node(ShopCurator.labels, "builtin", 0.24, G.C.ORANGE) }
                            },
                            button_node(">", "shopcurator_builtin_select", { step = 1 }, 0.45),
                            { n = G.UIT.B, config = { w = 0.12, h = 0.1 } },
                            button_node("Load", "shopcurator_builtin_load", { colour = G.C.BLUE }, 0.8),
                            { n = G.UIT.B, config = { w = 0.25, h = 0.1 } },
                            {
                                n = G.UIT.C,
                                config = { align = "cl", minw = 3.4 },
                                nodes = { ref_text_node(ShopCurator.labels, "status", 0.26, G.C.ORANGE) }
                            }
                        }
                    },
                    {
                        n = G.UIT.R,
                        config = { align = "tm", padding = 0.02 },
                        nodes = { list_columns() }
                    }
                }
            }
        }
    }, UI_SCALE)
end

if SMODS and SMODS.create_shop_card then
    local old_smods_create_shop_card = SMODS.create_shop_card
    function SMODS.create_shop_card(area)
        if config.force_shop_cards and curated_card_area(area) then
            return with_blocked_keys_banned("card_blocklist", function()
                return old_smods_create_shop_card(area)
            end)
        end
        return old_smods_create_shop_card(area)
    end
end

local old_create_card = create_card
function create_card(_type, area, legendary, _rarity, skip_materialize, soulable, forced_key, key_append)
    if config.force_shop_cards and curated_card_type(_type) and curated_card_area(area) then
        return with_blocked_keys_banned("card_blocklist", function()
            return old_create_card(_type, area, legendary, _rarity, skip_materialize, soulable, forced_key, key_append)
        end)
    end
    return old_create_card(_type, area, legendary, _rarity, skip_materialize, soulable, forced_key, key_append)
end

-- Steamodded asks SMODS.showman whether a card you already own may be
-- offered again (it answers yes while you hold Showman). Saying yes for
-- every Joker lets duplicates show up in the shop, packs and from cards
-- like Judgment, while Tarot, Planet and Spectral cards stay as normal.
if SMODS and SMODS.showman then
    local old_showman = SMODS.showman
    function SMODS.showman(card_key, ...)
        if config.enabled and config.allow_duplicate_jokers then
            local center = G and G.P_CENTERS and G.P_CENTERS[card_key]
            if center and center.set == "Joker" then
                return true
            end
        end
        return old_showman(card_key, ...)
    end
end

-- Skip Tags offered with each Small and Big Blind. If every Tag is Off the
-- game still needs one, so it falls back to its default (Handy Tag).
local old_get_next_tag_key = get_next_tag_key
function get_next_tag_key(...)
    local args = { ... }
    if config.force_tags then
        return with_blocked_keys_banned("tag_blocklist", function()
            return old_get_next_tag_key(unpack(args))
        end)
    end
    return old_get_next_tag_key(unpack(args))
end

local old_get_next_voucher_key = get_next_voucher_key
function get_next_voucher_key(...)
    local args = { ... }
    if config.force_vouchers then
        return with_blocked_keys_banned("voucher_blocklist", function()
            return old_get_next_voucher_key(unpack(args))
        end)
    end
    return old_get_next_voucher_key(unpack(args))
end

-- Steamodded fills the shop's voucher slots with SMODS.get_next_vouchers,
-- which reads get_current_pool('Voucher') directly instead of going through
-- get_next_voucher_key, so the hook above never ran for the shop. Wrapping
-- it here is what makes the voucher Off list apply to shop vouchers.
if SMODS and SMODS.get_next_vouchers then
    local old_smods_get_next_vouchers = SMODS.get_next_vouchers
    function SMODS.get_next_vouchers(...)
        local args = { ... }
        if config.force_vouchers then
            return with_blocked_keys_banned("voucher_blocklist", function()
                return old_smods_get_next_vouchers(unpack(args))
            end)
        end
        return old_smods_get_next_vouchers(unpack(args))
    end
end

-- The first shop of a run always offers a normal Buffoon pack, and the game
-- picks between the two versions without checking both against the Off
-- list. When exactly one of them is switched off, hand over the other.
local FIRST_SHOP_BUFFOON_KEYS = { "p_buffoon_normal_1", "p_buffoon_normal_2" }

local function only_allowed_first_buffoon()
    if not (G and G.GAME and G.P_CENTERS) or G.GAME.first_shop_buffoon then
        return nil
    end
    local allowed = {}
    for _, key in ipairs(FIRST_SHOP_BUFFOON_KEYS) do
        local center = G.P_CENTERS[key]
        if center and not is_center_blocked(center) then
            allowed[#allowed + 1] = center
        end
    end
    return #allowed == 1 and allowed[1] or nil
end

local old_get_pack = get_pack
function get_pack(_key, ...)
    local args = { ... }
    if config.enabled and config.force_boosters and _key == "shop_pack" then
        local first_buffoon = only_allowed_first_buffoon()
        if first_buffoon then
            G.GAME.first_shop_buffoon = true
            return first_buffoon
        end
        return with_blocked_keys_banned("booster_blocklist", function()
            return old_get_pack(_key, unpack(args))
        end)
    end
    return old_get_pack(_key, unpack(args))
end
