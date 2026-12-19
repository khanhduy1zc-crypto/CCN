extends SceneTree

# godot --script res://tools/generate_gu_skills.gd -- /tmp/gu_skills.png
# The optional sheet shows the same 96 px illustrations at HUD sizes.
# Each entry supplies a halo, two enamel colors and hand-drawn SVG paths
# in a 64-unit square. Leave space at top left for the hotkey.
const OUTPUT := "res://assets/gu_skills/"
const EMBLEMS := {
	"song_nguyet": ["16397a", "579fff", "92fffe", '''
<path fill="url(#enamel)" stroke="#eaffff" stroke-width="1.4" d="M44 6C13 13 16 36 39 36C4 50 0 11 44 6ZM20 58C51 51 48 28 25 28C60 14 64 53 20 58Z"/>
<path fill="#fff7bb" d="M38 10L40 16L46 18L40 20L38 26L36 20L30 18L36 16ZM26 38L28 44L34 46L28 48L26 54L24 48L18 46L24 44Z"/>
'''],
	"doc_cham": ["492678", "bd56fd", "fed3ff", '''
<path fill="url(#enamel)" stroke="#eedbff" stroke-width="1.5" d="M7 56L34 24L34 15L43 8L44 19L56 20L49 30L40 30Z"/>
<path fill="#fff" d="M7 56L37 25L40 26Z"/>
<path fill="#b5ff73" d="M46 34Q60 51 46 53Q33 51 46 34M19 22Q28 34 19 35Q11 34 19 22"/>
<path fill="none" stroke="#ebfaff" stroke-width="2" d="M26 24L39 37M46 48L49 45"/>
'''],
	"huyet_khi": ["791329", "fa314d", "ffbc72", '''
<path fill="url(#enamel)" stroke="#ffdfa1" stroke-width="1.5" d="M32 5C29 16 13 26 14 39C15 63 51 63 50 38C50 24 36 19 32 5Z"/>
<path fill="#821b39" d="M31 18Q32 30 44 37Q49 48 34 52Q12 44 31 18"/>
<path fill="#fff3cb" d="M28 26H36V34H44V41H36V49H28V41H20V34H28Z"/>
<path fill="#ff8892" d="M10 39Q4 21 23 14Q9 26 10 39M54 25Q61 43 43 55Q55 42 54 25"/>
'''],
	"nguyet_quang": ["185677", "17bee9", "aeffff", '''
<path fill="url(#enamel)" d="M46 7C28 11 20 33 33 41Q43 47 56 36C51 54 31 59 18 47C5 34 15 10 46 7Z"/>
<path fill="#edffff" d="M46 7C18 17 13 45 35 51C45 53 52 44 56 36C51 54 31 59 18 47C5 34 15 10 46 7Z"/>
<path fill="#fff2bb" d="M42 15Q43 26 54 28Q43 29 41 41Q39 30 29 29Q40 26 42 15M53 12L55 16L59 17L55 18L53 22L52 18L48 17L52 16Z"/>
<path fill="none" stroke="#8ffffc" stroke-width="1.5" d="M5 41Q11 56 28 59M8 30L8 35"/>
'''],
	"cuong_luc": ["883019", "ed6d18", "ffce53", '''
<g transform="rotate(-12 32 32)">
<path fill="url(#enamel)" stroke="#ffdd91" stroke-width="2" d="M13 31V17L20 14L23 16V11L30 10L33 13L40 12L43 17H49L52 21V35L44 45V52H21V43Z"/>
<path fill="#822413" d="M21 14L25 19V29L22 31ZM32 11L35 16V29H32ZM42 16L45 20L44 29H41ZM21 44L45 42L44 46H21Z"/>
<path fill="#fff0b5" d="M14 30V19L20 18L21 26H35L39 30L36 34H26L30 41L18 36Z"/>
<path fill="#ffda78" d="M19 47H46V53H19Z"/>
<path fill="#fff4cc" d="M24 12L30 11L31 17L25 19ZM34 14L39 13L41 18L35 19ZM44 19H49L51 23L45 24Z"/>
</g>
<path fill="#ffe588" d="M5 26L10 30L13 39L6 34ZM47 6L49 12L56 15L52 8ZM48 46L58 34L56 42Z"/>
'''],
	"trinh_sat": ["155e52", "28d988", "bdff9b", '''
<path fill="url(#enamel)" d="M5 34Q34 3 59 31Q32 64 5 34Z"/>
<path fill="#083034" d="M11 34Q32 15 53 31Q33 51 11 34Z"/>
<circle cx="32" cy="32" r="11" fill="url(#enamel)"/>
<path fill="#07242e" d="M32 22Q40 32 32 42Q24 32 32 22Z"/>
<circle cx="37" cy="28" r="3" fill="white"/>
<path fill="#fff4bd" d="M6 27Q16 15 26 14L31 6L37 13Q48 13 57 21Q31 10 6 27M6 41Q31 54 56 39L43 50L34 52L31 58L26 52Q15 51 6 41"/>
'''],
	"ngoc_bi": ["116057", "12bf9c", "acfff0", '''
<path fill="url(#enamel)" stroke="#fff3bf" stroke-width="2" d="M11 19L24 15L32 7L40 15L53 19Q52 47 32 57Q12 47 11 19Z"/>
<path fill="#075353" d="M16 23L26 19L32 13L38 19L48 23Q48 40 32 51Q17 41 16 23Z"/>
<path fill="#1e8b78" d="M32 13L38 19L48 23Q48 40 32 51Z"/>
<path fill="url(#enamel)" d="M32 18L44 30L32 46L20 30Z"/>
<path fill="#effff0" d="M20 30L32 18L29 30L32 46ZM32 18L44 30H36ZM46 9L48 14L54 15L48 16L46 22L45 16L40 15L45 14Z"/>
<path fill="#036063" d="M36 30L32 39L29 30L32 24Z"/>
'''],
	"thao_moc": ["39591b", "7bc02d", "f3ff80", '''
<path fill="url(#enamel)" d="M29 51Q10 51 7 24Q26 26 29 45C27 19 38 13 55 8Q55 38 35 40Q40 34 57 32Q52 50 35 51Z"/>
<path fill="#23502a" d="M30 53Q26 36 48 17Q33 36 34 48L50 38L34 54ZM28 50L13 32L30 47Z"/>
<path fill="#fffbbe" d="M28 56Q24 46 20 43Q31 47 31 52Q37 46 45 45L35 56ZM19 11L21 18L28 20L21 22L19 29L17 22L10 20L17 18Z"/>
<path fill="#edffa7" d="M32 30Q33 14 55 8Q41 15 32 30M7 24Q21 24 26 38Z"/>
'''],
	"anh_bo": ["423580", "7361ff", "f4cbff", '''
<path fill="url(#enamel)" d="M6 44Q18 38 28 20Q33 10 42 13Q52 15 56 29L50 32L46 42L52 45L19 54L35 43L12 50L21 40Z"/>
<path fill="#241948" d="M32 30Q38 23 52 27L45 42L39 40Z"/>
<path fill="#f6e9ff" d="M17 35L28 20Q33 10 42 13Q52 15 56 29Q41 22 32 30L24 37L37 35L10 48L22 36ZM19 54L46 42L52 45Z"/>
<path fill="#ffdc79" d="M37 31L44 32L50 29L46 36L41 35Z"/>
<path fill="#a893ff" d="M6 29L25 18L17 28ZM5 37L15 31L12 36ZM7 54L15 49L13 53Z"/>
<path fill="#ffdf95" d="M50 7L52 13L58 14L52 16L50 21L48 16L43 14L48 13Z"/>
'''],
	"hoi_nguyen": ["76501c", "ffac26", "fffba1", '''
<path fill="url(#enamel)" d="M32 6C34 15 47 23 47 34C47 54 17 55 17 34C17 24 30 14 32 6Z"/>
<path fill="#fffbd9" d="M32 6C30 19 11 38 34 49C22 50 14 40 18 28Q20 21 32 6Z"/>
<path fill="#fffbe7" d="M34 23Q34 32 43 33Q34 34 33 43Q32 34 25 33Q32 32 34 23Z"/>
<path fill="#f7b140" d="M41 17C62 24 61 47 40 53C57 44 56 29 41 17M20 18C-2 36 19 63 46 53C16 71 -6 34 20 18Z"/>
<path fill="#fff0a6" d="M13 36L16 48L25 50L16 52L13 58L11 51L5 49L11 47Z"/>
'''],
	"tuu_trung": ["86371a", "d85b24", "ffbc60", '''
<g transform="rotate(19 32 32)">
<path fill="url(#enamel)" stroke="#ffe7ab" stroke-width="2" d="M25 9H39L37 15C46 18 46 26 41 30C58 39 48 56 32 56S6 39 23 30C18 26 18 18 27 15Z"/>
<path fill="#ffecae" d="M28 16Q23 24 28 29Q18 24 28 16M25 32Q17 44 26 51Q10 44 25 32M23 8H41V13H23Z"/>
<path fill="#87211e" d="M20 28L44 27L42 32H22ZM32 33L42 42L32 52L22 42Z"/>
<path fill="#ffefab" d="M32 36Q40 46 32 47Q24 46 32 36M21 27H43V29H21Z"/>
</g>
<path fill="#ffbd54" d="M36 28Q55 26 52 44L46 51L46 41Q52 33 36 28Z"/>
<path fill="#ffe797" d="M11 22L14 28L19 30L13 31L11 37L10 31L5 29L10 28Z"/>
'''],
	"kiem_don": ["294b81", "4194f7", "c9f3ff", '''
<g transform="translate(2.2 2.2) scale(.93)">
<path fill="url(#enamel)" stroke="#edffff" stroke-width="1.5" d="M15 39L40 14L57 7L50 24L25 49Z"/>
<path fill="#f3ffff" d="M15 39L40 14L57 7L21 44Z"/>
<path fill="#114f90" d="M23 44L47 20L27 44Z"/>
<path fill="#fdd681" d="M8 51L19 40L12 33L10 26L38 54L31 52L24 45L13 56L8 57Z"/>
<path fill="#fffadc" d="M15 40L21 36L27 42L23 48ZM41 5L43 12L50 13L43 15L41 22L39 15L33 13L39 12Z"/>
<path fill="#5edcff" d="M9 23L32 11L19 21ZM33 49L55 30L48 42ZM37 54L57 43L48 52Z"/>
<circle cx="21" cy="42" r="3" fill="#086caa"/>
</g>
'''],
	"canh_duc": ["365989", "6eb2fd", "f7f5ff", '''
<path fill="url(#enamel)" d="M30 45Q30 23 17 21L6 13Q5 26 16 32L7 28Q10 39 20 40L12 39Q16 50 30 45M34 45Q34 23 47 21L58 13Q59 26 48 32L57 28Q54 39 44 40L52 39Q48 50 34 45Z"/>
<path fill="#fffdf3" d="M6 13Q13 19 19 19Q31 21 30 42Q28 31 21 29Q8 26 6 13M58 13Q51 19 45 19Q33 21 34 42Q36 31 43 29Q56 26 58 13M8 30L22 34L27 41L14 36ZM56 30L42 34L37 41L50 36Z"/>
<path fill="#ffdb8b" d="M32 7L34 15L41 17L34 19L32 26L30 19L23 17L30 15ZM27 44L32 33L37 44L32 56Z"/>
<path fill="#e7fbff" d="M21 49L28 47L31 56ZM43 49L36 47L33 56Z"/>
'''],
	"hoa_tien": ["96212a", "ee3422", "ff8d27", '''
<path fill="url(#enamel)" d="M25 56C4 52 4 34 17 24Q14 32 21 34C15 20 37 17 31 5Q47 11 44 27Q49 25 50 19C64 39 52 55 36 56Z"/>
<path fill="#ffc43d" d="M26 56C10 49 15 39 17 36Q19 42 26 43C20 29 40 23 36 14Q44 22 40 32Q38 39 43 38Q49 36 50 30Q55 48 36 56Z"/>
<path fill="#fff7c1" d="M31 57Q19 54 21 44Q24 50 29 47Q27 39 37 32Q34 49 44 41Q43 54 31 57Z"/>
<path fill="#ffae43" d="M14 22L18 13L22 10L21 17ZM49 17L46 6L53 13ZM7 31L8 25L11 26Z"/>
'''],
}

const PLATE := '''<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 64 64">
<defs>
<radialGradient id="aura" r="58%">
<stop stop-color="#{0}"/><stop offset=".58" stop-color="#{0}"/><stop offset="1" stop-color="#091727"/>
</radialGradient>
<linearGradient id="enamel" x1="0" y1="1" x2=".4" y2="0">
<stop stop-color="#{1}"/><stop offset="1" stop-color="#{2}"/>
</linearGradient>
</defs>
<rect x="1" y="1" width="62" height="62" rx="12" fill="url(#aura)"/>
<path stroke="#f8d99a" stroke-width="1.5" fill="none" d="M42 3H51Q61 3 61 13V22M3 42V51Q3 61 13 61H22"/>
<path fill="#e9be71" d="M4 18L6 21L4 24L2 21ZM60 40L62 43L60 46L58 43Z"/>
{3}</svg>
'''

func _initialize() -> void:
	if DirAccess.make_dir_recursive_absolute(OUTPUT) != OK:
		quit(1)
		return
	var icons := {}
	for id in EMBLEMS:
		var path: String = OUTPUT + id + ".svg"
		var svg := PLATE.format(EMBLEMS[id])
		var image := Image.new()
		if image.load_svg_from_string(svg) != OK or not _write(path, svg):
			quit(1)
			return
		icons[id] = path
	if not _write(OUTPUT + "manifest.json", JSON.stringify(icons, "\t") + "\n"):
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit()
	else:
		_preview.call_deferred(args[0])

func _write(path: String, content: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write " + path)
		return false
	return file.store_string(content)

func _preview(path: String) -> void:
	var backdrop := ColorRect.new()
	backdrop.size = root.get_visible_rect().size
	backdrop.color = Color("12222b")
	root.add_child(backdrop)
	var ids := EMBLEMS.keys()
	for i in ids.size():
		var image := Image.new()
		image.load_svg_from_string(FileAccess.get_file_as_string(OUTPUT + ids[i] + ".svg"))
		var texture := ImageTexture.create_from_image(image)
		var center := Vector2(92 + i % 7 * 182, 148 + floori(i / 7.0) * 338)
		for size in [144, 44, 32]:
			var icon := Sprite2D.new()
			icon.texture = texture
			icon.scale = Vector2.ONE * size / texture.get_width()
			icon.position = center
			if size == 44:
				icon.position += Vector2(-30, 106)
			if size == 32:
				icon.position += Vector2(30, 106)
			root.add_child(icon)
		var label := Label.new()
		label.text = ids[i]
		label.size.x = 180
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.position = center + Vector2(-90, 142)
		root.add_child(label)
	await RenderingServer.frame_post_draw
	quit(0 if root.get_texture().get_image().save_png(path) == OK else 1)
