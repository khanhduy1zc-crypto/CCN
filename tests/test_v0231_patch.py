"""Asset integrity and source integration checks, NOT runtime/F5 assertions."""
from pathlib import Path
from PIL import Image, ImageChops
import json, re, hashlib
R=Path(__file__).resolve().parents[1]
D=['S','SE','E','NE','N','NW','W','SW']

def test_production_sprite_atlas_size_transparency_and_8_views():
    for species in ['wolf','boar','wolf_crazy','wolf_king']:
        for state in ['idle','walk','run','attack','hit','death'] + (['charge'] if species=='boar' else []):
            path=R/'assets/production'/f'{species}_{state}_8dir.png'
            im=Image.open(path)
            assert im.mode=='RGBA' and im.size==(768,768),(species,state)
            assert im.getpixel((0,0))[3]==0
            views=[im.crop((2*128,i*96,3*128,(i+1)*96)).tobytes() for i in range(8)]
            assert len(set(views))==8,(species,state)
    for state in ['idle','walk','run','punch','kick','cast','hit','death','ride_idle','ride_move']:
        im=Image.open(R/'assets/production'/f'hero_{state}_8dir.png')
        assert im.mode=='RGBA' and im.size==(384,768)
        assert len(set(im.crop((2*64,i*96,3*64,(i+1)*96)).tobytes() for i in range(8)))==8

def test_walk_frames_are_not_repeated_images():
    for species,fw,fh in [('hero',64,96),('wolf',128,96),('boar',128,96)]:
        im=Image.open(R/'assets/production'/f'{species}_walk_8dir.png')
        for r in range(8):
            a=im.crop((0,r*fh,fw,(r+1)*fh))
            b=im.crop((2*fw,r*fh,3*fw,(r+1)*fh))
            assert ImageChops.difference(a,b).getbbox() is not None,(species,r)

def test_fire_in_gu_database_and_has_unique_icon():
    data=json.loads((R/'data/gu_database.json').read_text())
    gu={x['id']:x for x in data}
    assert gu['hoa_tien']['effect_key']=='fire_projectile' and gu['hoa_tien']['implemented']
    assert gu['hoa_tien']['mp']>0 and gu['hoa_tien']['cooldown']>0
    assert gu['hoa_tien']['required_rank']==1 and (R/'assets/gu_hoa_tien.png').exists()
    source=(R/'world/fire_projectile.gd').read_text()
    assert 'super.configure(main, start, facing, power)' in source
    assert '_draw()' in source and 'draw_colored_polygon' in source
    main=(R/'modules/main_controller.gd').read_text()
    assert '"fire_projectile"' in main and '_fire_flame()' in main
    assert 'get_skill_direction()' in main

def test_mobility_accessible_and_non_persistent_qa():
    main=(R/'modules/main_controller.gd').read_text()
    assert 'KEY_F8: start_mobility_qa()' in main
    assert 'start_mobility_qa()' in main
    assert 'if qa_mobility_session:' in main
    assert 'save_data.save_game()' in main
    assert '"kiem_don"' in main and '"canh_duc"' in main
    assert '"buy_hoa_tien"' in main
    hud=(R/'ui/touch_hud.gd').read_text()
    assert 'game.start_mobility_qa' in hud
    world=(R/'world/area_view.gd').read_text()
    assert 'can_traverse_segment' in world and 'is_walkable_world' in world
    for mapid in ['co_nguyet_trai','ngoai_trai','nui_thanh_mao','duoi_chan_nui']:
        assert (R/f'data/maps/{mapid}.json').exists()

def test_save_schema_not_touched():
    source=(R/'modules/save_data.gd').read_text()
    assert 'user://co_trung_v021.json' in source
    assert 'mobility_state' in source
    assert 'save_version' in source

def test_gdscript_indentation_no_tabs_and_spaces_mixed():
    main=(R/'modules/main_controller.gd').read_text()
    for line in main.splitlines():
        if line.strip() and line[:1].isspace():
            assert not line.startswith(' '),repr(line)
