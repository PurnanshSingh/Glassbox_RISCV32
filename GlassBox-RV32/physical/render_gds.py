import json
from hashlib import sha256
from pathlib import Path

import klayout.db as db
import klayout.lay as lay

out = Path("/out")
palette = {
    65: 0x192A46,
    66: 0x283054,
    67: 0x30375E,
    68: 0x335498,
    69: 0x0EB9C1,
    70: 0xFFBD4C,
    71: 0x5C6578,
    72: 0x527180,
}


def render(view, record, filename, pixels, os, target):
    path = out / filename
    view.save_image_with_options(str(path), pixels, pixels, 1, os, 1, target, False)
    record["exports"][filename] = {
        "pixels": pixels,
        "oversampling": os,
        "sha256": sha256(path.read_bytes()).hexdigest(),
        "frame_um": [target.left, target.bottom, target.right, target.top],
    }


for a, n, top in zip(
    "ABCDE", "14313", ["rv32_programmable_cpu", "rv32_b", "rv32_c", "rv32_d", "glassbox_rv32"]
):
    src = Path(f"/inputs/rv32_{a}/optimized_v{n}/6_final.gds")
    v = lay.LayoutView()
    v.load_layout(str(src), 0)
    v.max_hier()
    cv = v.active_cellview()
    cell = cv.cell
    box = cell.dbbox()
    assert cell.name == top and len(cv.layout().top_cells()) == 1
    assert abs(box.width() - box.height()) < 0.01 and box.width() < 1560
    print(a, cell.name, box, flush=True)
    v.set_config("background-color", "#0a1727")
    v.set_config("grid-visible", "false")
    v.set_config("text-visible", "false")
    visible = []
    for p in v.each_layer():
        key = p.source_layer
        p.visible = key in palette and p.source_datatype == 20
        if p.visible:
            p.fill_color = p.frame_color = palette[key]
            p.dither_pattern = 0
            visible.append(key)
    assert sorted(visible) == sorted(palette)
    c = box.center()
    frame = db.DBox(c.x - 780, c.y - 780, c.x + 780, c.y + 780)
    rec = dict(
        design=a,
        variant="optimized_v" + n,
        source=str(src.relative_to("/inputs")),
        sha256=sha256(src.read_bytes()).hexdigest(),
        cell=cell.name,
        dbu_um=cv.layout().dbu,
        bbox_um=[box.left, box.bottom, box.right, box.top],
        frame_um=[frame.left, frame.bottom, frame.right, frame.top],
        klayout=db.__version__,
        colors={f"{k}/20": f"#{val:06x}" for k, val in palette.items()},
        exports={},
    )

    render(v, rec, f"GDS-{a}.png", 1200, 3, frame)
    render(v, rec, f"GDS-{a}-full.png", 3600, 2, frame)
    if a == "E":
        render(v, rec, "GDS-E-detail.png", 1200, 3, db.DBox(495, 535, 755, 795))
        render(v, rec, "GDS-E-detail-full.png", 3600, 2, db.DBox(495, 535, 755, 795))
    (out / f"{a}.json").write_text(json.dumps(rec, indent=2))
    del cell, cv, v
