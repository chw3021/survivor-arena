extends SceneTree
## godot --headless --path . --script tools/gen_elemental_icons.gd
## Each glyph is one opaque pixel. Center and outline the silhouettes once.

const OUT := "res://assets/icons/elemental/"
const PALETTE := {
	"#": "111022", "n": "222036", "d": "394361", "s": "7182a0", "l": "c1d3df", "w": "fffce4",
	"b": "48263c", "h": "91452d", "a": "ee9233", "y": "ffdc54", "o": "ff781d", "r": "e13739",
	"x": "941e45", "v": "a241df", "p": "ff67b9", "i": "304492", "u": "327be0", "c": "57dffb",
	"m": "c1ff80", "g": "6bde58", "f": "22754b",
}

const WEAPONS := {
	"pierce_pistol": """
...lls................yy
...ddn................ad
..wwwwwwwwwwwwwwwwwwwwllls
.lssdsdsdllsnnnnnnnnnslldd
.sddsdslsssyyyyyyyyyylddnn
.ndddddddddaooooooooahddnn
..nnaaaaaaadsssssssssddnn
...dayyaahnnnnnnnnnnnn
...arrrxbd.sn..s
..hroorxb..n..sd
..hrxxxbnnndddd
.hroxxxb
.hrxyxb
.bxxxhb
.slllsd
.dddddn
""",
	"shotgun": """
................wwwwwwwwwwwll
...............lsssssssssllldd
...............dnnnnnnnnnsdsdd
...............sayyyaaaahsdssd
...............hddnnnyyynsdlld
...............nddnnyyynnsdlld
.ll............nddnyyynnnsslld
.ssaaalllllslllsndyyyyyyysslld
.dhhbbhbhbhbhbddndnnnnyynsdlld
.nhnnhnhnhnhnnddndnnnyynnsslld
.dd...nnnnnnnnnnddnnyynnnsslld
...............nddnnyynnnsdlld
...............hddnnynnnnsdsdd
...............sayyyaaaahsdssd
...............dnnnnnnnnnsdddn
...............llllllllllsssdn
................sccsddssddddn
""",
	"assault_rifle": """
......yyl............ll
......aad.............dwl
......nnn..............dwll
.ls..lwwwwllsyyyyyyya...dwl
.sdlldsssssdsdddddddh....swwl
.dddddncccndsswwwwwwwwwwwwwwwl
.nsnnnnuuunsldsssssssssssssssd
.nd..ddddddddnnnnnnnnnnnnsld
....ldssdayyadlnnnnnn...dsl
....dnnnallllahd........ds
....dn.ndsnnsdhd.......sc
.....s..asccsahd......c
......ssdayyadd......u
........nddsdd......s
............dddddddd
""",
	"flamethrower": """
.....wwwwwwll............
....lsssssssd............
....dccccccud............
....dwlccccud............
....dwlcuucud.........ll.
....dwcuuuiud.......llcll
....dcuuiiiid.....llcccld
..wwwwwwwwwwwwwwllsccuuld
.lsssssswssssslsdducuuiud
.sccswwwwwcusssldduuiiiud
.dcuussswsssdsslddiiiiisd
.nddddddddddddddnndssssd
....ssddd...sd.....nddd
....duidndddd
...duuid
...diidn
...dddd
""",
	"taser": """
..................lllllll
......lls......llwwwwwwwwld
.....swld.....lsssddddddssd
......nnn....sdddnpppppppn
...wwwwwwwwwwsnnnnnnnnnnn
..lsssssdlppvddn.........
.lsvvvvvdppwwppppppppppppppwww
.dsvpppndpwppvvvvvvvvvvvpppppp
.ndnnnnndppvvddn.........
...ddddddsdddsnnnnnnnnnnn
....ddsnd....sdddnpppppppn
....snnsn....dsssddddddssd
...dvvnd......llwwwwwwwwld
...dvnd.........dddddddd
..dsssd
..nnnnn
""",
	"sniper": """
..............yyall
.............aahhdll
............aah..bsll
...........aah....bsll
..........aah......bsl
.........aah........bld
........aah..........sld...g
.llaaaaahdssdddddddddnsd...mg
.syyyaaaaddgmmmmgggggggggggmmg
.dhhhhhhhnfgcgggffffffgggggggf
.nnnnnnnnnddffdddddddnss...gf
........aah..........sld...f
.........aah........bld
..........aah......bsl
...........aah....bsll
............aah..bsll
.............aahhdll
..............yyall
""",
	"emp_launcher": """
......................o
..................o..oyr
.................ryooyyar..r
..........ro..rroayylllyoror
...........ayoyyalwwwwlsayyyr
....r....royyalwlssddsslwlyar
.....ooyoayyalwssdayyadsllyr
......ayyoaylwssdaywwyadsllyo
.wwwwwwwwllawwdsnywlldanswwao
.ldddddddssayldsnawdsdhnsllyr
.dnhhbhhbnnaolsddnhahhndslayr
.nnnnnnn...raylssddddsslwlyao
.......rroooyaalwssssslwlayyr
.........royrroyalwwwwlayora
..............ryooayyyyaor
...............orrroroor
...................r
""",
	"grenade_launcher": """
.......sslls....yy
.......nnnnn....ad.....wwwwll
.ls..wwwwwwwwwwwwwwylllsllssd
.sdlldssssdsssssddsyslldddssd
.ddddssrrrsrrrssnnsasddnnnssd
.dnnndroooroooosyyhahddnnnssd
.n...srooorooorshaahydsnnnssd
.....srrxxrxxrrshahasssnnnssd
.....dxxxxxxxxxdnnhassddddssd
.....nndddddddddnnnndddsssdnd
.....dsdn...sn..dn.....ddddd
....dsndn..s...sd
....dnddn..ndddd
...dsndd
...dnddn
...nnnn
""",
}

const SUPPORTS := {
	"oil_tank": """
......lls
......ddn..lllll
.....ssss.ssddss
....sdddddss..sd
...lyyyyyyyyyyas
..lyaahhhhhhhahs
..laannnnnnnnnhs
..lannddaddddnhs
..landddyddddnhs
..landdyyydddnhs
..landayyyaddnhs
..lanawyyyaadnhs
..lanayyyyaadnhs
..sanndaaadddnhs
..sayyyyyyyyaahs
..sdddddddddddds
...nnnnnnnnnnnn
""",
	"water_drone": """
.......cc
.......uu
.llll..dd....llll.
wwwww.wwwwww.wwwww
..sd.lssssssl.sd
..ddssciiiicssdd
...nslimwwiclsn
....dslcmuulsd
.....dddddddd
........cc
........ii
.........c
........cmc
.......cwccc
.......cwccu
.......uccui
........uui
""",
	"frost_moon": """
......wwww
....wwccu
...wwccu.....w
..lwccui....wcw
..wccuui.....w
.lwccuiu........
.lwccuiu...c..c
.lwccuui....cu
.lwcccuui.ccwccc
.lwcccuuii..cu
..lcccccuuiicicu
..lcccuuucuuuui
...lcuuuuuuuui
....luuuuuuii
.....liiiii
""",
	"spore_pack": """
......ggmmm
....gmwmgggg
...gmgggmgfgg
...ggffggggff
....ffggffg
..ss.lwwl.ss
.lsdlwwwwlds
.lsgmmmmmgsl
.lsgwgggggsl
.sfgmggggfss
.sdfffffffds
sdnhyyyyyahnss
sdyhhaaaahhads
sdhhhmwghhhhds
sdhhhgffhhhhds
.nnnhhhhhhnnn
...nnnnnnnn
""",
	"rod": """
.......y
......yw
.....yyd.....c
..c..yyd....cc
..cc.sls...cc
...ccsls..ccccc
.ccccsls....cc
..cc.dsd...cc
.cc.sayyas.c
.c..dnhhnd
....sayyas
....dnhhnd
....sayyas
....dddddd
...slwwwwls
..sdddddddsd
..nnnnnnnnnn
""",
	"mine_drone": """
.lllll......lllll
llsllllyyyyalllsll
..sd..aahhha..sd
..dd.lwwwwwwl.dd
...nlsdddddddsn
....dsdywwydsd
.....dddoondd
.....nhhhahhn
....dd......dd
...sd..llll..ds
...dn.saaaad.nd
....dsrrrrrrsd
....droooorrrd
.....drxxxxrd
......dddddd
.....nn....nn
""",
	"shield": """
.......ww
.....wwyyww
...wwyyaayyww
.wwyyaaaaaayyww
.wyassssssssayl
.wasdllssllsdal
.wasdllssllsdal
.wasdllwwllsdal
.wasdllwwllsdal
.lasdllssllsdas
..lasdlsslsdas
..lasdsssssdas
...laasddsaas
....layddyas
.....layyas
......lass
.......ss
""",
	"ember": """
........a
.......aya
.......oyor
.....r.oyyar
....rrroyya..o
....royyawyorr
...rooyywwyyoor
...royywwwyyyor
...roywwwwyyyrr
..llrryyyyyrrll
..dlsorrorrosld
..ndlsdddddsldn
...ndsyyyyysdn
....nddhhhddn
......sslls
......ddddd
.....sllllls
.....ddddddd
""",
}


func sprite(rows: String, width: int) -> Image:
	var lines := rows.split("\n", false)
	var length := 0
	for line in lines:
		length = maxi(length, line.length())
	assert(length <= width - 2 and lines.size() <= 18)
	var start := Vector2i(width - length, 20 - lines.size()) / 2
	var img := Image.create_empty(width, 20, false, Image.FORMAT_RGBA8)
	for y in lines.size():
		var line := lines[y]
		for x in line.length():
			if line[x] == ".":
				continue
			var at := start + Vector2i(x, y)
			for dir in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if img.get_pixelv(at + dir).a == 0:
					img.set_pixelv(at + dir, Color(PALETTE["#"]))
			img.set_pixelv(at, Color(PALETTE[line[x]]))
	return img


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	var sheet := Image.create_empty(160, 112, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("101322"))
	var index := 0
	for group in [WEAPONS, SUPPORTS]:
		for id in group:
			var img := sprite(group[id], 32 if group == WEAPONS else 20)
			if img.save_png(OUT + id + ".png") != OK:
				push_error("Cannot write " + id)
				quit(1)
				return
			var origin := Vector2i(index % 4, index / 4) * Vector2i(40, 28)
			sheet.fill_rect(Rect2i(origin + Vector2i.ONE, Vector2i(38, 26)), Color("282e45"))
			sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), origin + Vector2i(20 - img.get_width() / 2, 4))
			index += 1
	sheet.resize(960, 672, Image.INTERPOLATE_NEAREST)
	quit(sheet.save_png("res://build/elemental-icons.png"))
