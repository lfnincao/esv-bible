--[[
ESV Bible verse overlay for OBS Studio (Lua)

Install:
1. Copy this file anywhere (or keep it in esv-bible).
2. OBS -> Tools -> Scripts -> "+" -> select esv_bible_overlay.lua.
3. Add a "Text (GDI+)" source (Windows) or "Text (FreeType 2)" (macOS/Linux)
   to the scene where you want the overlay.
4. In the script panel set "Bible path" to your by_chapter folder
   (the one containing 01_Genesis, 02_Exodus, ...).
5. Choose that text source in "Text source", pick book/chapter/verses,
   then press "Show verse" or bind the hotkeys (Settings -> Hotkeys).

Verse range:
- "Verse to" = 0 means through the last verse of the chapter.

Display modes:
- Lower third: 36 pt, bottom-aligned, 1200x420 extents.
- Fullscreen: 96 pt, centered, 1600x1200 extents.
  Position/resize the text source in your scene to taste.
]]

obs = obslua

local stored_settings = nil
local show_hotkey_id = obs.OBS_INVALID_HOTKEY_ID
local clear_hotkey_id = obs.OBS_INVALID_HOTKEY_ID

local cached_bible_path = ""
local book_list = {}

local BOOK_FOLDERS = {
	"01_Genesis", "02_Exodus", "03_Leviticus", "04_Numbers",
	"05_Deuteronomy", "06_Joshua", "07_Judges", "08_Ruth",
	"09_I_Samuel", "10_II_Samuel", "11_I_Kings", "12_II_Kings",
	"13_I_Chronicles", "14_II_Chronicles", "15_Ezra", "16_Nehemiah",
	"17_Esther", "18_Job", "19_Psalms", "20_Proverbs",
	"21_Ecclesiastes", "22_Song_of_Solomon", "23_Isaiah", "24_Jeremiah",
	"25_Lamentations", "26_Ezekiel", "27_Daniel", "28_Hosea",
	"29_Joel", "30_Amos", "31_Obadiah", "32_Jonah",
	"33_Micah", "34_Nahum", "35_Habakkuk", "36_Zephaniah",
	"37_Haggai", "38_Zechariah", "39_Malachi",
	"40_Matthew", "41_Mark", "42_Luke", "43_John",
	"44_Acts", "45_Romans", "46_I_Corinthians", "47_II_Corinthians",
	"48_Galatians", "49_Ephesians", "50_Philippians", "51_Colossians",
	"52_I_Thessalonians", "53_II_Thessalonians", "54_I_Timothy",
	"55_II_Timothy", "56_Titus", "57_Philemon", "58_Hebrews",
	"59_James", "60_I_Peter", "61_II_Peter", "62_I_John",
	"63_II_John", "64_III_John", "65_Jude", "66_Revelation_of_John"
}

local function trim(p)
	if not p or p == "" then return "" end
	return (p:gsub("[\\/]+$", ""))
end

local function path_join(a, b)
	a = trim(a)
	if a == "" then return b end
	return a .. "/" .. b
end

local function folder_to_title(folder)
	local t = folder:match("^%d+_(.+)$") or folder
	return t:gsub("_", " ")
end

local function file_exists(path)
	local f = io.open(path, "r")
	if f then f:close() return true end
	return false
end

local function default_bible_path()
	local sp = script_path()
	if not sp or sp == "" then return "" end
	return trim(sp) .. "/by_chapter"
end

local function scan_books(root)
	root = trim(root)
	if root == "" then return {} end
	local result = {}
	for _, folder in ipairs(BOOK_FOLDERS) do
		local probe = path_join(root, folder .. "/Chapter_01.md")
		if file_exists(probe) then
			table.insert(result, {folder = folder, title = folder_to_title(folder)})
		end
	end
	return result
end

local function ensure_books(root)
	root = trim(root)
	if root == "" then
		book_list = {}
		cached_bible_path = ""
		return
	end
	if root == cached_bible_path and #book_list > 0 then return end
	cached_bible_path = root
	book_list = scan_books(root)
end

local function count_chapters(root, folder)
	root = trim(root)
	if root == "" or folder == "" then return 0 end
	local n = 0
	for i = 1, 200 do
		local p = path_join(root, folder .. string.format("/Chapter_%02d.md", i))
		if file_exists(p) then
			n = i
		else
			break
		end
	end
	return n
end

local function parse_chapter(path)
	local verses = {}
	local maxv = 0
	local f = io.open(path, "r")
	if not f then return verses, 0 end
	for line in f:lines() do
		local num, text = line:match("^(%d+)%.%s+(.+)$")
		if num then
			local vi = tonumber(num)
			if vi then
				verses[vi] = text:gsub("%s+$", "")
				if vi > maxv then maxv = vi end
			end
		end
	end
	f:close()
	return verses, maxv
end

local function get_chapter_path(s)
	local root = trim(obs.obs_data_get_string(s, "bible_path"))
	local folder = obs.obs_data_get_string(s, "book_folder")
	local ch = obs.obs_data_get_int(s, "chapter_num")
	if root == "" or folder == "" or ch < 1 then return nil end
	return path_join(root, folder .. string.format("/Chapter_%02d.md", ch))
end

local function get_max_verse(s)
	local p = get_chapter_path(s)
	if not p then return 0 end
	local _, maxv = parse_chapter(p)
	return maxv
end

local function build_text(s)
	local p = get_chapter_path(s)
	if not p then return "" end
	local verses, maxv = parse_chapter(p)
	if maxv < 1 then return "(No verses found)" end
	local vfrom = obs.obs_data_get_int(s, "verse_from")
	local vto = obs.obs_data_get_int(s, "verse_to")
	if vfrom < 1 then vfrom = 1 end
	if vfrom > maxv then vfrom = maxv end
	if vto == 0 then vto = maxv end
	if vto < vfrom then vto = vfrom end
	if vto > maxv then vto = maxv end
	local lines = {}
	if obs.obs_data_get_bool(s, "show_reference") then
		local folder = obs.obs_data_get_string(s, "book_folder")
		local ch = obs.obs_data_get_int(s, "chapter_num")
		local title = folder_to_title(folder)
		if vfrom == vto then
			table.insert(lines, string.format("%s %d:%d", title, ch, vfrom))
		else
			table.insert(lines, string.format("%s %d:%d-%d", title, ch, vfrom, vto))
		end
	end
	for i = vfrom, vto do
		if verses[i] then
			table.insert(lines, string.format("%d %s", i, verses[i]))
		end
	end
	if #lines == 0 then return "(No text)" end
	return table.concat(lines, "\n")
end

local function update_text_source(source_name, text, mode)
	if not source_name or source_name == "" then return end
	local src = obs.obs_get_source_by_name(source_name)
	if src == nil then return end
	local s = obs.obs_data_create()
	obs.obs_data_set_string(s, "text", text)
	local font = obs.obs_data_create()
	obs.obs_data_set_string(font, "face", "Arial")
	if mode == "fullscreen" then
		obs.obs_data_set_int(font, "size", 96)
		obs.obs_data_set_string(s, "align", "center")
		obs.obs_data_set_string(s, "valign", "center")
		obs.obs_data_set_bool(s, "extents", true)
		obs.obs_data_set_bool(s, "extents_wrap", true)
		obs.obs_data_set_int(s, "extents_cx", 1600)
		obs.obs_data_set_int(s, "extents_cy", 1200)
	else
		obs.obs_data_set_int(font, "size", 36)
		obs.obs_data_set_string(s, "align", "center")
		obs.obs_data_set_string(s, "valign", "bottom")
		obs.obs_data_set_bool(s, "extents", true)
		obs.obs_data_set_bool(s, "extents_wrap", true)
		obs.obs_data_set_int(s, "extents_cx", 1200)
		obs.obs_data_set_int(s, "extents_cy", 420)
	end
	obs.obs_data_set_obj(s, "font", font)
	obs.obs_source_update(src, s)
	obs.obs_data_release(font)
	obs.obs_data_release(s)
	obs.obs_source_release(src)
end

local function set_source_visible(source_name, vis)
	if not source_name or source_name == "" then return end
	local current = obs.obs_frontend_get_current_scene()
	if current == nil then return end
	local scene = obs.obs_scene_from_source(current)
	if scene then
		local item = obs.obs_scene_find_source(scene, source_name)
		if item then
			obs.obs_sceneitem_set_visible(item, vis)
		end
	end
	obs.obs_source_release(current)
end

function esv_show(s)
	local src_name = obs.obs_data_get_string(s, "text_source")
	local mode = obs.obs_data_get_string(s, "display_mode")
	if mode ~= "fullscreen" then mode = "lower_third" end
	update_text_source(src_name, build_text(s), mode)
	set_source_visible(src_name, true)
end

function esv_clear(s)
	local src_name = obs.obs_data_get_string(s, "text_source")
	local mode = obs.obs_data_get_string(s, "display_mode")
	if mode ~= "fullscreen" then mode = "lower_third" end
	update_text_source(src_name, "", mode)
	set_source_visible(src_name, false)
end

function esv_on_path_modified(props, prop, settings)
	cached_bible_path = ""
	local root = obs.obs_data_get_string(settings, "bible_path")
	ensure_books(root)
	local bp = obs.obs_properties_get(props, "book_folder")
	if bp then
		obs.obs_property_list_clear(bp)
		for _, b in ipairs(book_list) do
			obs.obs_property_list_add_string(bp, b.title, b.folder)
		end
	end
	return true
end

function esv_on_book_modified(props, prop, settings)
	local root = obs.obs_data_get_string(settings, "bible_path")
	local folder = obs.obs_data_get_string(settings, "book_folder")
	local ch_count = math.max(1, count_chapters(root, folder))
	local chp = obs.obs_properties_get(props, "chapter_num")
	if chp then obs.obs_property_int_set_limits(chp, 1, ch_count, 1) end
	local ch = obs.obs_data_get_int(settings, "chapter_num")
	if ch > ch_count then obs.obs_data_set_int(settings, "chapter_num", ch_count) end
	return true
end

function esv_on_chapter_modified(props, prop, settings)
	local maxv = math.max(1, get_max_verse(settings))
	local vf = obs.obs_properties_get(props, "verse_from")
	local vt = obs.obs_properties_get(props, "verse_to")
	if vf then obs.obs_property_int_set_limits(vf, 1, maxv, 1) end
	if vt then obs.obs_property_int_set_limits(vt, 0, maxv, 1) end
	return true
end

function esv_btn_show(props, prop)
	if stored_settings then esv_show(stored_settings) end
	return false
end

function esv_btn_clear(props, prop)
	if stored_settings then esv_clear(stored_settings) end
	return false
end

function esv_hotkey_show(pressed)
	if pressed and stored_settings then esv_show(stored_settings) end
end

function esv_hotkey_clear(pressed)
	if pressed and stored_settings then esv_clear(stored_settings) end
end

function script_description()
	return "ESV Bible verse overlay.\n\nSet the Bible path to your by_chapter folder, pick a text source, select book/chapter/verses, then Show or use hotkeys."
end

function script_defaults(settings)
	obs.obs_data_set_default_string(settings, "bible_path", default_bible_path())
	obs.obs_data_set_default_string(settings, "text_source", "")
	obs.obs_data_set_default_string(settings, "book_folder", "")
	obs.obs_data_set_default_int(settings, "chapter_num", 1)
	obs.obs_data_set_default_int(settings, "verse_from", 1)
	obs.obs_data_set_default_int(settings, "verse_to", 0)
	obs.obs_data_set_default_string(settings, "display_mode", "lower_third")
	obs.obs_data_set_default_bool(settings, "show_reference", true)
end

function script_properties()
	local props = obs.obs_properties_create()

	local pp = obs.obs_properties_add_path(props, "bible_path",
		"Bible path (by_chapter folder)", obs.OBS_PATH_DIRECTORY, "", "")
	obs.obs_property_set_modified_callback(pp, esv_on_path_modified)

	local root = ""
	if stored_settings then
		root = obs.obs_data_get_string(stored_settings, "bible_path")
	end
	if root == "" then root = default_bible_path() end
	ensure_books(root)

	local bp = obs.obs_properties_add_list(props, "book_folder", "Book",
		obs.OBS_COMBO_TYPE_LIST, obs.OBS_COMBO_FORMAT_STRING)
	for _, b in ipairs(book_list) do
		obs.obs_property_list_add_string(bp, b.title, b.folder)
	end
	obs.obs_property_set_modified_callback(bp, esv_on_book_modified)

	local chp = obs.obs_properties_add_int(props, "chapter_num", "Chapter", 1, 200, 1)
	obs.obs_property_set_modified_callback(chp, esv_on_chapter_modified)

	local vf = obs.obs_properties_add_int(props, "verse_from", "Verse from", 1, 200, 1)
	obs.obs_property_set_modified_callback(vf, esv_on_chapter_modified)
	local vt = obs.obs_properties_add_int(props, "verse_to", "Verse to (0=end)", 0, 200, 1)

	local mp = obs.obs_properties_add_list(props, "display_mode", "Display mode",
		obs.OBS_COMBO_TYPE_LIST, obs.OBS_COMBO_FORMAT_STRING)
	obs.obs_property_list_add_string(mp, "Lower third", "lower_third")
	obs.obs_property_list_add_string(mp, "Fullscreen", "fullscreen")

	obs.obs_properties_add_bool(props, "show_reference", "Show reference line")

	local sp = obs.obs_properties_add_list(props, "text_source", "Text source",
		obs.OBS_COMBO_TYPE_LIST, obs.OBS_COMBO_FORMAT_STRING)
	obs.obs_property_list_add_string(sp, "(none)", "")
	local sources = obs.obs_enum_sources()
	if sources then
		for _, source in ipairs(sources) do
			local sid = obs.obs_source_get_unversioned_id(source)
			if sid == "text_gdiplus" or sid == "text_ft2_source" then
				local name = obs.obs_source_get_name(source)
				obs.obs_property_list_add_string(sp, name, name)
			end
		end
		obs.source_list_release(sources)
	end

	obs.obs_properties_add_button(props, "btn_show", "Show verse", esv_btn_show)
	obs.obs_properties_add_button(props, "btn_clear", "Clear verse", esv_btn_clear)

	return props
end

function script_update(settings)
	stored_settings = settings
end

function script_load(settings)
	stored_settings = settings
	show_hotkey_id = obs.obs_hotkey_register_frontend(
		"esv_bible.show", "ESV Bible: Show verse", esv_hotkey_show)
	clear_hotkey_id = obs.obs_hotkey_register_frontend(
		"esv_bible.clear", "ESV Bible: Clear verse", esv_hotkey_clear)
	local a = obs.obs_data_get_array(settings, "esv_bible.show")
	if a then
		obs.obs_hotkey_load(show_hotkey_id, a)
		obs.obs_data_array_release(a)
	end
	local b = obs.obs_data_get_array(settings, "esv_bible.clear")
	if b then
		obs.obs_hotkey_load(clear_hotkey_id, b)
		obs.obs_data_array_release(b)
	end
end

function script_save(settings)
	local a = obs.obs_hotkey_save(show_hotkey_id)
	obs.obs_data_set_array(settings, "esv_bible.show", a)
	obs.obs_data_array_release(a)
	local b = obs.obs_hotkey_save(clear_hotkey_id)
	obs.obs_data_set_array(settings, "esv_bible.clear", b)
	obs.obs_data_array_release(b)
end

function script_unload()
end
