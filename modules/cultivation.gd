extends RefCounted
class_name Cultivation021

# Source logic: aptitude affects essence ocean capacity and regeneration.
# Balance values below are game-specific tuning, NOT quoted from the novel.
const STAGES: Array[String] = ["Sơ giai", "Trung giai", "Cao giai", "Đỉnh phong"]
var awakened: bool = false
var aptitude: float = 44.0
var rank: int = 1
var stage: int = 0
var progress: float = 0.0
var essence: float = 0.0
const ABSORB_DURATION: float = 2.8
var absorbing: bool = false
var absorb_timer: float = 0.0
var nurturing: bool = false

func max_essence() -> float:
	return 44.0 + float(rank - 1) * 11.0  # Gameplay scaling, aptitude C=44 at rank I.

func regen_per_second() -> float:
	return 0.30 + aptitude * 0.011 + float(rank - 1) * 0.12

func awaken() -> void:
	if awakened:
		return # One-time awakening: never wipe essence on duplicate calls.
	awakened = true
	aptitude = 44.0
	rank = 1
	stage = 0
	progress = 0.0
	essence = max_essence() * 0.55

func can_absorb(inv: GuInventory021) -> bool:
	return awakened and not absorbing and inv.count("nguyen_thach") > 0 and essence < max_essence() - 0.01

func start_absorption(inv: GuInventory021) -> bool:
	if not can_absorb(inv):
		return false
	if not inv.spend("nguyen_thach", 1):
		return false
	absorbing = true
	absorb_timer = ABSORB_DURATION
	nurturing = false
	return true

func tick(delta: float, hold_nurture: bool = false) -> void:
	if not awakened:
		return
	if absorbing:
		absorb_timer -= delta
		if absorb_timer <= 0.0:
			absorbing = false
			absorb_timer = 0.0
			essence = minf(max_essence(), essence + 14.0)
		return
	essence = minf(max_essence(), essence + regen_per_second() * delta)
	if (nurturing or hold_nurture) and progress < 100.0 and essence >= delta * 1.8:
		essence -= delta * 1.8
		progress = minf(100.0, progress + delta * (1.1 + aptitude / 85.0))

func can_breakthrough(inv: GuInventory021) -> bool:
	if not awakened or absorbing or progress < 99.99:
		return false
	if rank >= 3 and stage >= 3:
		return false
	var cost: float = 12.0 + float(rank - 1) * 8.0
	if essence < cost:
		return false
	if stage == 3 and inv.count("nguyen_thach") < rank + 1:
		return false
	return true

func breakthrough(inv: GuInventory021) -> bool:
	if not can_breakthrough(inv):
		return false
	var cost: float = 12.0 + float(rank - 1) * 8.0
	if stage == 3:
		if not inv.spend("nguyen_thach", rank + 1):
			return false
	essence -= cost
	progress = 0.0
	nurturing = false
	stage += 1
	if stage > 3:
		rank += 1
		stage = 0
	return true

func consume(amount: float) -> bool:
	if amount < 0.0 or not awakened or absorbing or essence < amount:
		return false
	essence -= amount
	return true

func label() -> String:
	if not awakened:
		return "Chưa Khai Khiếu"
	return "%s chuyển · %s" % [["Nhất", "Nhị", "Tam"][clampi(rank - 1, 0, 2)], STAGES[clampi(stage, 0, 3)]]

func serialize() -> Dictionary:
	return {"awakened": awakened, "aptitude": aptitude, "rank": rank, "stage": stage, "progress": progress, "essence": essence, "absorb_timer": absorb_timer if absorbing else 0.0}

func restore(data: Dictionary) -> void:
	awakened = bool(data.get("awakened", awakened))
	aptitude = clampf(float(data.get("aptitude", aptitude)), 15.0, 95.0)
	rank = clampi(int(data.get("rank", rank)), 1, 3)
	stage = clampi(int(data.get("stage", stage)), 0, 3)
	progress = clampf(float(data.get("progress", progress)), 0.0, 100.0)
	essence = clampf(float(data.get("essence", essence)), 0.0, max_essence())
	absorb_timer = clampf(float(data.get("absorb_timer", 0.0)), 0.0, ABSORB_DURATION) if awakened else 0.0
	absorbing = absorb_timer > 0.0
	nurturing = false
