"""Regression test for v0.21 crash: area banner used before HUD setup."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def test_hud_setup_happens_before_open_area():
    main = (ROOT / "modules" / "main_controller.gd").read_text(encoding="utf-8")
    ready = main.split("func _ready() -> void:", 1)[1].split("\nfunc _open_area(", 1)[0]
    assert ready.index("hud.setup(self)") < ready.index('_open_area(save_data.area_id, "start", true)')


def test_banner_and_toast_guarded_when_not_built():
    hud = (ROOT / "ui" / "touch_hud.gd").read_text(encoding="utf-8")
    show_area = hud.split("func show_area(name: String) -> void:", 1)[1].split("\nfunc ", 1)[0]
    show_message = hud.split("func show_message(message: String) -> void:", 1)[1].split("\nfunc ", 1)[0]
    assert show_area.index("if banner == null") < show_area.index("banner.text = name")
    assert show_message.index("if toast == null") < show_message.index("toast.text = message")
