--[[
Turns the plain category names in a book entry into feeds to open.

OPDS entries name their categories in prose and leave it at that: no address, and no scheme
saying where the name comes from. Flibusta files every genre under a group and an id, and
publishes the whole table as one small file, so the names can be resolved without walking its
genre tree. See tools/gen_flibusta_genres.lua for how models/flibusta_genres.lua is made.

That table only describes one site, which is why this asks the catalog's address first.
--]]

local url = require("socket.url")

local Genres = {}

local flibusta_genres -- loaded on first use

--- Root of the site a catalog URL belongs to, without any path.
-- @param catalog_url string
-- @return string|nil
local function siteRoot(catalog_url)
	local parsed = type(catalog_url) == "string" and url.parse(catalog_url)
	if not parsed or not parsed.scheme or not parsed.host then
		return nil
	end
	local root = parsed.scheme .. "://" .. parsed.host
	if parsed.port then
		root = root .. ":" .. parsed.port
	end
	return root
end

--- Feed holding everything filed under a category, if this site is one we know.
-- @param catalog_url string Address of the catalog the book came from
-- @param name string Category name as the entry gives it
-- @return string|nil Absolute address of the genre feed
function Genres.feedFor(catalog_url, name)
	local root = siteRoot(catalog_url)
	if not root or not root:lower():find("flibusta", 1, true) then
		return nil
	end
	if not flibusta_genres then
		flibusta_genres = require("models.flibusta_genres")
	end
	local genre = flibusta_genres[name]
	if not genre then
		return nil
	end
	return string.format("%s/opds/genres/%s/%d", root, url.escape(genre[1]), genre[2])
end

return Genres
