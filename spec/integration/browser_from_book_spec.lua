-- Opening a feed from the details of a book, and coming back to the book with Back.
local helper = require("helper")
local permissive = require("support.permissive")
local ui_stub = require("support.ui")

describe("a feed opened from the details of a book", function()
	local OPDSBrowser, ui, remove_stand_ins, browser, loads, dialog, built, memory

	local function cover_menu()
		local CoverMenu = {}
		function CoverMenu:extend(subclass)
			subclass = subclass or {}
			subclass.__index = subclass
			return setmetatable(subclass, { __index = self })
		end
		function CoverMenu:switchItemTable(title, items, itemnumber)
			self.item_table = items
			self.page = math.ceil((itemnumber or 1) / self.perpage)
			self.shown_title = title
		end
		function CoverMenu:updateItems(select_number)
			self.select_number = select_number
		end
		function CoverMenu:onCloseWidget() end
		function CoverMenu:onNextPage() end
		return CoverMenu
	end

	local function items(prefix, count)
		local list = {}
		for index = 1, count do
			list[index] = { title = prefix .. index, acquisitions = { { href = "/" .. index, type = "application/epub+zip" } } }
		end
		return list
	end

	local function cover_memory()
		return { cleared = 0, clear = function(self) self.cleared = self.cleared + 1 end }
	end

	before_each(function()
		helper.reset()
		ui = ui_stub.new()
		remove_stand_ins = permissive.install()
		local stubs = { ["ui.menus.cover_menu"] = cover_menu() }
		for name, stub in pairs(ui.stubs) do stubs[name] = stub end
		built = {}
		stubs["ui.dialogs.book_info_dialog"] = {
			build = function(_, item)
				built[#built + 1] = item
				return { details = item }
			end,
		}
		OPDSBrowser = helper.load("ui.browser", stubs)
		memory = cover_memory()
		browser = setmetatable({
			catalog_title = "New books",
			paths = { { url = "/opds", title = "Library" }, { url = "/new", title = "New books" } },
			item_table = items("book", 20),
			title_bar = { setTitle = function() end },
			page = 2,
			page_num = 4,
			perpage = 6,
			_cover_memory = memory,
		}, OPDSBrowser)
		loads = {}
		browser.loadCatalog = function(_, url, _, callback)
			loads[#loads + 1] = { url = url, callback = callback }
			return true
		end
		dialog = { details = browser.item_table[9] }
	end)

	after_each(function()
		remove_stand_ins()
		helper.reset()
	end)

	local function jump(url)
		browser:updateCatalog(url, false, {
			title = "Genre", online = true, from_book = { item = browser.item_table[9], dialog = dialog },
		})
	end

	it("keeps the details and the page when the feed does not load", function()
		local list = browser.item_table
		jump("/genre")
		loads[1].callback(nil)

		assert.equal(list, browser.item_table)
		assert.equal(2, #browser.paths)
		assert.is_nil(browser.paths[2].book)
		assert.equal(memory, browser._cover_memory)
	end)

	it("comes back to the same item and its details without loading the page again", function()
		local list, book = browser.item_table, browser.item_table[9]
		jump("/genre")
		loads[1].callback({ items = items("other", 3) })
		assert.equal(3, #browser.paths)
		assert.equal("Genre", browser.catalog_title)
		assert.is_nil(browser._cover_memory)
		local genre_covers = cover_memory()
		browser._cover_memory = genre_covers

		browser:onReturn()

		assert.equal(1, #loads)
		assert.equal(2, #browser.paths)
		assert.equal(list, browser.item_table)
		assert.equal("New books", browser.catalog_title)
		assert.equal(2, browser.page)
		assert.equal(3, browser.select_number)
		assert.same({ book }, built)
		assert.equal(memory, browser._cover_memory)
		assert.equal(0, memory.cleared)
		assert.equal(1, genre_covers.cleared)
	end)

	it("loads the page as usual once the reader has been back", function()
		jump("/genre")
		loads[1].callback({ items = items("other", 3) })
		browser:onReturn()
		browser:onReturn()

		assert.equal(2, #loads)
		assert.equal("/opds", loads[2].url)
	end)

	it("frees the covers of an earlier page when another book is left, and all of them at the end", function()
		jump("/genre")
		loads[1].callback({ items = items("other", 9) })
		local second = cover_memory()
		browser._cover_memory = second
		jump("/author")
		loads[2].callback({ items = items("more", 3) })
		assert.equal(1, memory.cleared)
		assert.equal(0, second.cleared)

		browser:onCloseWidget()
		assert.equal(1, second.cleared)
	end)
end)
