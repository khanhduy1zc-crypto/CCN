extends SaveData021

func load_game() -> bool:
	cultivation.awaken()
	cultivation.rank = 2
	quest_progress["khai_khieu"] = true
	inventory.obtain_gu("canh_duc")
	inventory.loadout[5] = "canh_duc"
	defeated["open_world_3d/boss_thiet_bi_tru_vuong"] = true
	area_positions["open_world_3d"] = {"x": OpenWorld3D.get_river_center_x(0.0), "y": 6.0, "z": 0.0}
	mobility_state = {"mode": "wings", "upkeep": 1.35, "altitude": 58.0, "safe_x": 44.0, "safe_y": 0.0}
	return true
