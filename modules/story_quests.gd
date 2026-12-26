extends RefCounted
class_name StoryQuests025

# Cổ Chân Nhân Stage 3 story progression, map boss specs, and authentic NPC/building dialogs.

const BOSS_ZONES: Array[String] = ["ngoai_trai", "duoi_chan_nui", "nui_thanh_mao", "bi_dong_hoa_tuu"]

static func _quest_progress(save_data) -> Dictionary:
	if save_data == null:
		return {}
	if save_data is Dictionary:
		var qp: Variant = save_data.get("quest_progress", {})
		return qp if qp is Dictionary else {}
	if save_data.quest_progress is Dictionary:
		return save_data.quest_progress
	return {}

static func _cultivation_rank(save_data) -> int:
	if save_data == null:
		return 0
	if save_data is Dictionary:
		var cult: Variant = save_data.get("cultivation", {})
		if cult is Dictionary:
			return int(cult.get("rank", 0))
		return 0
	if save_data.cultivation != null:
		return int(save_data.cultivation.rank)
	return 0

static func current_objective(save_data) -> Dictionary:
	var qp: Dictionary = _quest_progress(save_data)
	if bool(qp.get("qa_session", false)):
		return {
			"chapter": "Chế Độ QA · Tự Do Thử Nghiệm",
			"goal": "Thử Cổ (0–9), tập bay và săn thủ lĩnh",
			"completed": false
		}
	var rank: int = _cultivation_rank(save_data)
	if not bool(qp.get("khai_khieu", false)):
		return {
			"chapter": "Chương 1 · Trọng Sinh Cổ Nguyệt",
			"target_id": "academy",
			"goal": "Tới Học đường gặp Gia lão làm lễ Khai Khiếu",
			"completed": false
		}
	if not bool(qp.get("boss_ngoai_trai", false)):
		return {
			"chapter": "Chương 2 · Ngoại Trại Dã Trư",
			"target_id": "boss_thiet_bi_tru_vuong",
			"goal": "Hạ Thiết Bì Trư Vương ở phía Đông. Dùng Nguyệt Quang ngắt cú giậm.",
			"completed": false
		}
	if not bool(qp.get("boss_duoi_chan_nui", false)):
		return {
			"chapter": "Chương 3 · Thương Đội Chân Núi",
			"target_id": "boss_cuong_lang_vuong",
			"goal": "Tới Chợ Dưới Chân Núi (Tây) diệt Cuồng Lang Vương",
			"completed": false
		}
	if rank < 2:
		return {
			"chapter": "Chương 4 · Đột Phá Nhị Chuyển",
			"goal": "Ôn dưỡng (T), đột phá (B) lên Nhị chuyển để nhận Song Nguyệt Cổ",
			"completed": false
		}
	if not bool(qp.get("boss_nui_thanh_mao", false)):
		return {
			"chapter": "Chương 5 · Đỉnh Thanh Mao",
			"target_id": "boss_bach_thu_vuong",
			"goal": "Hạ Bách Thú Vương trên núi Thanh Mao (Bắc) để nhận Độc Châm Cổ",
			"completed": false
		}
	if not bool(qp.get("boss_bi_dong_hoa_tuu", false)):
		return {
			"chapter": "Chương 6 · Bí Động Hoa Tửu",
			"target_id": "boss_hoa_tuu_khoi_loi",
			"goal": "Vào Hang sâu · Hoa Tửu (Bắc Thanh Mao) hạ Hoa Tửu Khôi Lỗi Vương",
			"completed": false
		}
	if not bool(qp.get("hoa_tuu_claimed", false)):
		return {
			"chapter": "Chương 6 · Bí Động Hoa Tửu",
			"target_id": "inheritance_altar",
			"goal": "Đến Đài Truyền Thừa phía Bắc Bí Động để nhận Tửu Trùng",
			"completed": false
		}
	return {
		"chapter": "Hoàn Thành Thanh Mao Sơn · Truyền Thừa",
		"goal": "Đạt Tam chuyển để nhận Huyết Khí Cổ" if rank < 3 else "Đã đoạt truyền thừa Hoa Tửu Hành Giả · Tự do hành tẩu giang hồ",
		"completed": true
	}

# Both maps should point to the local portal when the objective is in the other world.
static func map_target_id(save_data, in_cavern: bool) -> String:
	var target := str(current_objective(save_data).get("target_id", ""))
	if target.is_empty():
		return ""
	var cave_goal := target in ["boss_hoa_tuu_khoi_loi", "inheritance_altar"]
	if cave_goal == in_cavern:
		return target
	return "exit_cavern" if in_cavern else "deep_cave"

static func boss_spec_for_map(map_id: String) -> Dictionary:
	match map_id:
		"ngoai_trai":
			return {
				"id": "boss_thiet_bi_tru_vuong",
				"name": "Thiết Bì Trư Vương",
				"kind": "boar",
				"is_boar_boss": true,
				"x": 26,
				"y": 18,
				"hp": 145,
				"rank": 1,
				"concealed": false
			}
		"duoi_chan_nui":
			return {
				"id": "boss_cuong_lang_vuong",
				"name": "Cuồng Lang Vương",
				"kind": "crazy_wolf",
				"mini_boss": true,
				"x": 66,
				"y": 26,
				"hp": 165,
				"rank": 2
			}
		"nui_thanh_mao":
			return {
				"id": "boss_bach_thu_vuong",
				"name": "Bách Thú Vương",
				"kind": "boss",
				"is_boss": true,
				"x": 0,
				"y": -76,
				"hp": 200,
				"rank": 2
			}
		"bi_dong_hoa_tuu":
			return {
				"id": "boss_hoa_tuu_khoi_loi",
				"name": "Hoa Tửu Khôi Lỗi Vương",
				"kind": "boss",
				"x": 0,
				"y": -20,
				"hp": 260,
				"rank": 2
			}
	return {}

static func on_enemy_defeated(save_data, map_id: String, enemy_id: String, is_boss_enemy: bool) -> Dictionary:
	var qp: Dictionary = {}
	if save_data != null:
		if save_data is Dictionary:
			if not save_data.has("quest_progress") or not (save_data["quest_progress"] is Dictionary):
				save_data["quest_progress"] = {}
			qp = save_data["quest_progress"]
		elif save_data.quest_progress is Dictionary:
			qp = save_data.quest_progress
	# Bosses can chase the player across zone boundaries.
	if is_boss_enemy:
		for zone in BOSS_ZONES:
			if boss_spec_for_map(zone)["id"] == enemy_id:
				map_id = zone
				break
	if bool(qp.get("boss_" + map_id, false)):
		return {}
	if map_id == "ngoai_trai" and enemy_id == "boss_thiet_bi_tru_vuong":
		qp["boss_ngoai_trai"] = true
		return {
			"milestone": "Hạ Thiết Bì Trư Vương · +8 nguyên thạch! Nhặt chiến lợi phẩm rồi xem mục tiêu trên bản đồ.",
			"reward_stones": 8,
			"grant_gu": ""
		}
	if map_id == "duoi_chan_nui" and enemy_id == "boss_cuong_lang_vuong":
		qp["boss_duoi_chan_nui"] = true
		return {
			"milestone": "Đã diệt Cuồng Lang Vương! Hãy ôn dưỡng đột phá Nhị Chuyển rồi lên Núi Thanh Mao.",
			"reward_stones": 10,
			"grant_gu": "thao_moc"
		}
	if map_id == "nui_thanh_mao" and enemy_id == "boss_bach_thu_vuong":
		qp["boss_nui_thanh_mao"] = true
		return {
			"milestone": "Đã bình định Bách Thú Vương trên Thanh Mao Sơn! Hãy tiến vào Hang sâu · Hoa Tửu.",
			"reward_stones": 15,
			"grant_gu": ""
		}
	if map_id == "bi_dong_hoa_tuu" and enemy_id == "boss_hoa_tuu_khoi_loi":
		qp["boss_bi_dong_hoa_tuu"] = true
		return {
			"milestone": "Đã hạ Hoa Tửu Khôi Lỗi Vương! Hãy tới Đài Truyền Thừa lĩnh ngộ bí mật Hoa Tửu Hành Giả!",
			"reward_stones": 25,
			"grant_gu": ""
		}
	return {}

static func _chapter_guide_line(save_data) -> String:
	var obj: Dictionary = current_objective(save_data)
	return "Hướng đi hiện tại (%s): %s." % [str(obj.get("chapter", "")), str(obj.get("goal", ""))]

static func npc_dialog(special: String, info: Dictionary, save_data) -> Dictionary:
	var npc_name: String = str(info.get("name", "Tộc nhân"))
	var guide: String = _chapter_guide_line(save_data)
	match special:
		"herbalist":
			return {
				"lines": [
					"Thanh Mao Sơn linh khí dày đặc, quanh Cổ Nguyệt Sơn Trại mọc không ít linh thảo giải độc và trị thương.",
					"Xuân Thu Thiền tuy ngủ yên trong Không Khiếu, nhưng Cổ sư đi săn vẫn cần Thảo Mộc Cổ giữ mạng.",
					guide
				],
				"options": [
					{"id": "buy_herb", "label": "Mua linh thảo (2 nguyên thạch)"},
					{"id": "buy_thao_moc", "label": "Thảo Mộc Cổ (10 nguyên thạch)"},
					{"id": "close", "label": "Rời đi"}
				]
			}
		"guard":
			return {
				"lines": [
					"Cổ Nguyệt Sơn Trại dựa lưng vào Thanh Mao Sơn, ngoài cổng là rừng sâu đầy dã thú và lang đàn rình rập.",
					"Nghe nói lang triều sắp động, Thiết Bì Trư Vương ở Ngoại Trại và Cuồng Lang Vương dưới chân núi đều hung hãn khác thường.",
					guide
				],
				"rumor": "Tuần sơn báo: lang đàn tụ ở phía tây dưới chân núi, Trư Vương chiếm bãi đất phía đông. Ra khỏi trại nhớ mang theo Thảo Mộc Cổ và giữ chân nguyên cho Nguyệt Quang.",
				"options": [
					{"id": "rumor", "label": "Hỏi tình hình tuần sơn"},
					{"id": "close", "label": "Rời đi"}
				]
			}
		"hunter":
			return {
				"lines": [
					"Ta theo dấu ở Ngoại Trại đã mấy hôm: con Thiết Bì Trư Vương da dày như sắt, húc đổ cả thân trúc!",
					"Vệt đỏ vừa hiện thì né ngang. Đợi nó giơ chân giậm đất, bắn Nguyệt Quang trúng mình nó rồi xông vào đánh!",
					guide
				],
				"rumor": "Trư Vương ở phía Đông. Né ngang khi vệt đỏ hiện ra. Lúc thấy vòng tròn giậm đất, bắn Nguyệt Quang ngắt chiêu hoặc chạy ra ngoài!",
				"options": [
					{"id": "rumor", "label": "Hỏi mẹo đối phó Trư Vương"},
					{"id": "buy_herb", "label": "Mua linh thảo dự phòng (2 nguyên thạch)"},
					{"id": "close", "label": "Rời đi"}
				]
			}
		"cave":
			return {
				"lines": [
					"Xưa kia Hoa Tửu Hành Giả từng đại chiến cường giả Cổ Nguyệt ngay trên đỉnh Thanh Mao Sơn rồi lưu lại bí mật trong sơn động.",
					"Nay hang sâu phía bắc bị Bách Thú Vương chiếm giữ; tiếng gầm của nó chấn động cả chân nguyên, chưa đạt Nhị Chuyển chớ liều lĩnh.",
					guide
				],
				"rumor": "Đỉnh Thanh Mao Sơn có Bách Thú Vương trấn giữ hang sâu. Chưa đạt Nhị Chuyển, chưa đủ chân nguyên thì đừng liều vào Bí Động Hoa Tửu phía sau nó.",
				"options": [
					{"id": "rumor", "label": "Nghe chuyện Thanh Mao Sơn"},
					{"id": "close", "label": "Rời đi"}
				]
			}
		"thanh_mao_patrol":
			return {
				"lines": [
					"Đường sơn đạo này ta tuần mỗi ngày: phía đông là Đầm Nguyệt Quang, trúc lâm che lối, phía tây có Đài Đá Cổ bỏ hoang từ đời trước.",
					"Càng lên cao lang càng dữ, đỉnh núi lại có Bách Thú Vương trấn giữ. Chân nguyên chưa đầy thì đừng ham hang đá phía đông bắc, đá rơi không báo trước đâu.",
					guide
				],
				"rumor": "Sơn đạo phía bắc càng lên càng dữ: Cuồng Lang Vương ở tây bắc, Bách Thú Vương trên đỉnh. Đầm Nguyệt Quang ở phía đông có linh thảo, nhưng đừng lội xuống nước lạnh.",
				"options": [
					{"id": "rumor", "label": "Hỏi tình hình Thanh Mao Sơn"},
					{"id": "close", "label": "Tiếp tục lên núi"}
				]
			}
		"moon_pond":
			return {
				"lines": [
					"Đầm này tộc ta xây từ lâu để hứng nguyệt quang; đêm trăng sáng, mặt nước sáng như gương, Nguyệt Quang Cổ trong Không Khiếu cũng rục rịch theo.",
					"Quanh bờ đầm và trong trúc lâm mọc linh thảo tốt lắm. Nhưng nhớ: hái thuốc thì được, đừng lội xuống đầm, nước lạnh thấu xương đấy.",
					guide
				],
				"rumor": "Quanh bờ đầm Nguyệt Quang và trúc lâm mọc linh thảo tốt. Hái thuốc thì được, đừng lội xuống đầm; nước lạnh thấu xương, Nguyệt Quang Cổ cũng khó tụ quang dưới nước.",
				"options": [
					{"id": "buy_herb", "label": "Mua linh thảo (2 nguyên thạch)"},
					{"id": "rumor", "label": "Hỏi chuyện đầm Nguyệt Quang"},
					{"id": "close", "label": "Rời đi"}
				]
			}
	# Villagers with a daily round of their own get their own conversation:
	# academy nerves, market prices, gu feeding and clan gossip.
	var by_id: Dictionary = {
		"student_a": [
			"Mai học đường mở đại điển Khai Khiếu. Tư chất chia giáp, ất, bính, đinh — ai cũng mong nguyên hải của mình rộng một chút.",
			"Nghe nói Phương Nguyên thiên phú dị bẩm. Nhưng Gia lão bảo: tư chất chỉ quyết định khởi đầu, đường dài còn ở cơ duyên và nghị lực.",
		],
		"student_b": [
			"Ta lén xem sổ chép của chấp sự rồi: năm nay thiếu niên khai khiếu đông hơn hẳn mọi năm.",
			"Bạch gia và Hùng gia cũng khai khiếu cùng mùa. Ba nhà Thanh Mao Sơn, nhà nào có giáp đẳng là nhà ấy nở mày nở mặt.",
		],
		"academy_scribe": [
			"Ta chép danh sách khai khiếu cho học đường: tên, tuổi, tư chất, từng dòng đều phải rõ ràng để gia tộc còn trợ cấp nguyên thạch.",
			"Khảo hạch học đường không chỉ nhìn cảnh giới. Ai chăm ôn dưỡng Không Khiếu, ai nuôi cổ khéo, đều được ghi vào sổ.",
		],
		"herb_vendor": [
			"Dược thảo quanh trại hái lúc sương tan là tốt nhất. Thanh tâm thảo giải độc, linh thảo trị thương — đi săn chớ quên trữ sẵn.",
			"Dược sư Lâm dặn ta: cổ trùng cũng như người, ăn uống điều độ mới khỏe. Thảo mộc cổ đói là yếu đi trông thấy.",
		],
		"gufood_vendor": [
			"Nguyệt Quang Cổ ăn nguyệt lan hoa, một con một tháng tốn không ít nguyên thạch. Nuôi cổ là nuôi cả một cái miệng ăn đấy.",
			"Muốn cổ khỏe thì cho ăn đúng bữa, đừng để nó đói rồi mới cuống cuồng chạy chợ như ta hồi trẻ.",
		],
		"village_child": [
			"Đợi ta mười lăm tuổi, ta cũng vào học đường khai khiếu, nhận Nguyệt Quang Cổ rồi lên Thanh Mao Sơn săn sói!",
			"Các anh học đường bảo tư chất giáp đẳng là oách nhất. Ta thì chỉ cần đừng đinh đẳng là được rồi...",
		],
		"chicken_granny": [
			"Hồi trẻ bà cũng khai khiếu ở học đường này. Tư chất bính đẳng, tu cả đời mới tới nhị chuyển, vậy mà cũng nuôi được đàn gà này.",
			"Người trẻ các con cơ duyên lớn hơn bà. Chỉ nhớ: nguyên thạch khó kiếm, đừng phung phí vào những thứ phù phiếm.",
		],
		"water_carrier": [
			"Giếng trại nuôi cả sơn trại: học đường, quán trọ, nhà nào cũng uống nước này. Một ngày ta gánh mười chuyến là ít.",
			"Cổ sư các ngươi tu luyện trên núi, còn bọn ta giữ cho trại có nước, có cơm. Sơn trại mạnh là nhờ cả hai phía đấy.",
		],
		"tea_guest": [
			"Trà xanh Thanh Mao uống vào tỉnh cả người. Ngồi đây nghe chuyện ba nhà Cổ Nguyệt, Bạch, Hùng còn thú hơn nghe kể chuyện.",
			"Nghe đồn lang triều sắp động. Thương đội dưới núi mà không lên được, giá nguyên thạch trong trại lại đội lên cho xem.",
		],
	}
	var npc_id: String = str(info.get("id", ""))
	if by_id.has(npc_id):
		var id_lines: Array = (by_id[npc_id] as Array).duplicate()
		id_lines.append(guide)
		return {
			"lines": id_lines,
			"options": [
				{"id": "rumor", "label": "Nghe tin trong trại"},
				{"id": "close", "label": "Rời đi"}
			]
		}
	return {
		"lines": [
			"%s khẽ chắp tay hành lễ theo quy củ Cổ Nguyệt Sơn Trại." % npc_name,
			"Từ ngày Bách Thú Vương xuất hiện trên Thanh Mao Sơn, Cổ sư trẻ ai nấy đều chăm chỉ luyện Nguyệt Quang Cổ.",
			guide
		],
		"rumor": "Trong trại đang bàn chuyện lang triều: học đường giục đệ tử ôn dưỡng Không Khiếu, thợ săn thì dặn né vệt đỏ của Trư Vương ở Ngoại Trại phía đông.",
		"options": [
			{"id": "rumor", "label": "Nghe tin trong trại"},
			{"id": "close", "label": "Rời đi"}
		]
	}

static func building_dialog(interact_kind: String, building_data: Dictionary, save_data) -> Dictionary:
	var title: String = str(building_data.get("label", "Công trình"))
	var building_id: String = str(building_data.get("id", ""))
	var kind: String = building_id if building_id in ["deep_cave", "exit_cavern", "inheritance_altar"] else interact_kind
	var qp: Dictionary = _quest_progress(save_data)
	var rank: int = _cultivation_rank(save_data)
	var guide: String = _chapter_guide_line(save_data)
	match kind:
		"academy":
			if not bool(qp.get("khai_khieu", false)):
				return {
					"title": title,
					"lines": [
						"Học đường Cổ Nguyệt — nơi các thiếu niên năm mười lăm tuổi bước vào đại điển Khai Khiếu.",
						"Hãy tìm Gia lão học đường để thức tỉnh Không Khiếu, nhận Nguyệt Quang Cổ và bước đầu khống chế Xuân Thu Thiền.",
						guide
					],
					"options": [
						{"id": "awaken", "label": "Thực hiện lễ Khai Khiếu"},
						{"id": "close", "label": "Rời đi"}
					]
				}
			return {
				"title": title,
				"lines": [
					"Học đường vang vọng lời giảng của Gia lão: dùng nguyên thạch hấp thu (R), ôn dưỡng vách Không Khiếu (T) và đột phá (B).",
					"Đệ tử Cổ Nguyệt hiện đạt %d chuyển — muốn tiến lên Thanh Mao Sơn bình định Bách Thú Vương phải đủ Nhị Chuyển." % maxi(1, rank),
					guide
				],
				"options": [
					{"id": "aperture", "label": "Xem Không Khiếu"},
					{"id": "close", "label": "Rời đi"}
				]
			}
		"shrine":
			return {
				"title": title,
				"lines": [
					"Từ đường Cổ Nguyệt thờ nhất đại tổ sư — người đặt nền móng Nguyệt Quang Cổ truyền thừa tại Thanh Mao Sơn.",
					"Tĩnh tọa trước bài vị tổ tiên giúp bình ổn tâm thần, tiêu hao 1 nguyên thạch có thể hồi đầy chân nguyên trong Không Khiếu."
				],
				"rumor": "Gia huấn Cổ Nguyệt khắc trên bia: 'Nguyệt quang tụ nơi Không Khiếu, tu hành quý ở bền bỉ. Ôn dưỡng mỗi ngày, chớ ham săn thú mà quên vách khiếu.'",
				"options": [
					{"id": "shrine_meditate", "label": "Minh tưởng hồi đầy chân nguyên (1 nguyên thạch)"},
					{"id": "rumor", "label": "Chiêm ngưỡng gia huấn"},
					{"id": "close", "label": "Rời đi"}
				]
			}
		"craft":
			return {
				"title": title,
				"lines": [
					"Xưởng luyện Cổ của Cổ Nguyệt Sơn Trại nồng mùi dược thảo và nguyên thạch nghiền mịn.",
					"Luyện Cổ tuy hung hiểm, nhưng có thể tinh luyện 2 Cổ liệu + 1 Linh thảo thành 4 Nguyên thạch tinh khiết phục vụ tu hành."
				],
				"options": [
					{"id": "refine_stones", "label": "Luyện 2 Cổ liệu + 1 Linh thảo -> 4 Nguyên thạch"},
					{"id": "sell_beast_parts", "label": "Đổi vật phẩm săn thú -> Nguyên thạch"},
					{"id": "close", "label": "Rời đi"}
				]
			}
		"tea":
			return {
				"title": title,
				"lines": [
					"Hương trà xanh Thanh Mao quyện cùng lời đồn về Ngũ chuyển ma đầu Hoa Tửu Hành Giả năm xưa.",
					"Tương truyền Hoa Tửu Hành Giả từng lưu lại Tửu Trùng kỳ dị trong sơn động bí mật — kẻ hữu duyên mới luyện hóa được."
				],
				"rumor": "Truyền thuyết kể Hoa Tửu Hành Giả để lại Tửu Trùng trong Bí Động sau hang sâu trên đỉnh núi. Ai hạ được Khôi Lỗi Vương trấn đàn mới tiếp nhận được truyền thừa ấy.",
				"options": [
					{"id": "rumor", "label": "Nghe truyền thuyết Tửu Trùng"},
					{"id": "close", "label": "Rời đi"}
				]
			}
		"watch":
			return {
				"title": title,
				"lines": [
					"Trạm gác Ngoại Trại dựng bằng trúc già Thanh Mao, nơi thợ săn và Cổ sư tuần sơn băng bó vết thương.",
					"Ngoài trạm là lãnh địa của Thiết Bì Trư Vương — nhớ giữ thể lực trước khi khiêu chiến.",
					guide
				],
				"options": [
					{"id": "outpost_heal", "label": "Băng bó nghỉ tạm (+30 sinh lực)"},
					{"id": "close", "label": "Rời đi"}
				]
			}
		"deep_cave", "cave":
			return {
				"title": title,
				"lines": [
					"Cửa hang sâu trên đỉnh Thanh Mao Sơn nồng nặc huyết khí và tiếng gầm rung chuyển cả vách đá!",
					"Sâu trong thạch thất phía sau còn ẩn giấu lối vào Bí Động Hoa Tửu Hành Giả — nơi lưu lại truyền thừa Ngũ Chuyển năm xưa.",
					guide
				],
				"rumor": "Dấu chân Bách Thú Vương in sâu quanh cửa hang, móng vuốt cào rách cả đá. Nó trấn giữ đỉnh núi này; muốn vào Bí Động phải qua mặt nó hoặc đủ sức đối đầu.",
				"options": [
					{"id": "enter_hoa_tuu", "label": "Bước vào Bí Động Hoa Tửu"},
					{"id": "rumor", "label": "Quan sát dấu chân Bách Thú Vương"},
					{"id": "close", "label": "Rời đi"}
				]
			}
		"exit_cavern":
			return {
				"title": title,
				"lines": [
					"Lối ra thông lên Hang sâu trên đỉnh Thanh Mao Sơn, hơi sương núi lạnh lẽo ùa vào khe đá.",
					guide
				],
				"options": [
					{"id": "exit_hoa_tuu", "label": "Quay về Núi Thanh Mao"},
					{"id": "close", "label": "Ở lại Bí Động"}
				]
			}
		"inheritance_altar":
			if bool(qp.get("hoa_tuu_claimed", false)):
				return {
					"title": title,
					"lines": ["Ngươi đã tiếp nhận Truyền Thừa Hoa Tửu.", guide],
					"options": [{"id": "close", "label": "Rời đi"}]
				}
			if bool(qp.get("boss_bi_dong_hoa_tuu", false)):
				return {
					"title": title,
					"lines": [
						"Đài Truyền Thừa Hoa Tửu tỏa hương tửu linh nồng đượm, ánh ngọc bích và hổ phách hòa quyện trên bia đá cổ.",
						"Hoa Tửu Khôi Lỗi Vương đã bị đánh bại — cơ duyên truyền thừa của Ngũ Chuyển ma đầu đang mở ra trước mắt!",
						guide
					],
					"options": [
						{"id": "claim_hoa_tuu", "label": "Tiếp nhận Truyền Thừa Hoa Tửu"},
						{"id": "close", "label": "Rời đi"}
					]
				}
			return {
				"title": title,
				"lines": [
					"Trên Đài Truyền Thừa khắc đầy đạo ngân cổ xưa và bầu rượu linh khí phát sáng.",
					"Cổ trận phong ấn vẫn đang khóa chặt: phải hạ gục Hoa Tửu Khôi Lỗi Vương trấn giữ thánh đàn trước mới có thể lĩnh ngộ truyền thừa!",
					guide
				],
				"options": [
					{"id": "close", "label": "Rời đi"}
				]
			}
	return {
		"title": title,
		"lines": [
			"%s — một công trình yên tĩnh giữa Cổ Nguyệt Sơn Trại." % title,
			guide
		],
		"options": [
			{"id": "close", "label": "Rời đi"}
		]
	}
