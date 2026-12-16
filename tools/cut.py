"""Cuts the Codex sheets in art/sheets into game images.

    python tools/cut.py        # everything

cards_N  -> art/cards/<id>.png   (six square illustrations per sheet, card order from data/cards.json)
foes_N   -> art/foes/<id>.png    (magenta keyed, trimmed)
relics   -> art/relics/<id>.png, icons -> art/icons/<id>.png
frames   -> art/ui/card_mask.png, card_face.png
bg_*, host -> art/bg/<name>.jpg
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SHEETS = ROOT / "art" / "sheets"

FOES = [["page", "gossip", "duellist", "lutist", "torch", "notary"],
        ["captain", "diva", "host_full", "hero_h", "hero_d", "threefaced"],
        ["stagehand", "mime", "claqueur", "understudy", "ballerina", "critic"],
        ["bass", "automaton", "reflection", "footman", "sleepwalker", "lamplighter"],
        ["guard", "seer", "executioner", "twins", "usurer", "clockmaker"],
        ["impresario", "prompter", "double", "mirrorlady", "doge", "maestro"],
        ["pedant", "pickpocket", "janus", "moulder", "jealous", "widow"]]
ICONS5 = ["back", "owl", "bell", "bell_off", "lang", "discard"]
SEALS = ["seal_mask", "seal_face", "seal_nf", "seal_manner", "seal_copy", "seal_temp"]
ICONS4 = ["atk", "shield", "heal", "hurt", "all", "once"]
ICONS3 = ["comp", "ward", "regrow", "vengeful", "dampen", "monotone"]
PEOPLE = ["hero_g", "hero_f", "hero_p", "hero_s", "hero_x", "host_bare"]
CREW = ["woodknight", "ragdoll", "jester", "ballerina", "kite", "raven", "drummer", "giant"]
ICONS2 = ["gilt", "lace", "seal", "crack", "shard", "crew", "calendar", "album", "lock", "chest", "palazzo", "retal",
          "dn", "steal", "seek", "anchor", "mirror", "wreath", "door", "candle", "moon", "gear", "scroll", "burn"]
ICONS = ["atk", "shield", "mask", "broken", "ail", "weak", "str", "cour", "beat", "gold", "heart", "sleeve",
         "flip", "deck", "duel", "elite", "event", "shop", "rest", "boss", "hourglass", "letter", "quill", "star"]


def key(im):
    """Magenta background -> transparency, with the pink fringe pulled back to the local colour."""
    a = np.asarray(im.convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mag = (np.minimum(r, b) - g) / 255.0
    alpha = np.clip(1.0 - (mag - 0.12) / 0.30, 0.0, 1.0)
    excess = np.clip(np.minimum(r, b) - g - 20, 0, None) * (alpha < 1.0)
    out = np.dstack([r - excess, g, b - excess, alpha * 255.0])
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")


def trim(im, pad=4):
    box = im.split()[3].point(lambda v: 255 if v > 24 else 0).getbbox()
    if box is None:
        return im
    x0, y0, x1, y1 = box
    return im.crop((max(0, x0 - pad), max(0, y0 - pad), min(im.width, x1 + pad), min(im.height, y1 + pad)))


def fit(im, size):
    im = im.copy()
    im.thumbnail((size, size), Image.LANCZOS)
    return im


def grid(name, cols, rows, ids, out_dir, size):
    src = SHEETS / f"{name}.png"
    if not src.exists():
        print("missing", name)
        return
    im = key(Image.open(src))
    cw, ch = im.width / cols, im.height / rows
    out_dir.mkdir(parents=True, exist_ok=True)
    for i, id_ in enumerate(ids):
        cx, cy = i % cols, i // cols
        cell = im.crop((int(cx * cw), int(cy * ch), int((cx + 1) * cw), int((cy + 1) * ch)))
        fit(trim(cell), size).save(out_dir / f"{id_}.png")


def cards(sheet="cards", suffix=""):
    """cards_N -> art/cards/<id>.png; face_N (the otherworldly Face side) -> art/cards/<id>_f.png."""
    data = json.loads((ROOT / "data" / "cards.json").read_text(encoding="utf-8"))
    out = ROOT / "art" / "cards"
    out.mkdir(parents=True, exist_ok=True)
    for n in range(0, len(data), 6):
        src = SHEETS / f"{sheet}_{n // 6}.png"
        if not src.exists():
            print("missing", src.name)
            continue
        im = Image.open(src).convert("RGB")
        cw, ch = im.width / 3, im.height / 2
        for i, c in enumerate(data[n:n + 6]):
            cx, cy = i % 3, i // 3
            inset = 12
            cell = im.crop((int(cx * cw) + inset, int(cy * ch) + inset, int((cx + 1) * cw) - inset, int((cy + 1) * ch) - inset))
            cell.resize((256, 256), Image.LANCZOS).save(out / f"{c['id']}{suffix}.png")


def events():
    """events_N -> art/events/<id>.png (six square vignettes per sheet, events.json order)."""
    ids = [e["id"] for e in json.loads((ROOT / "data" / "events.json").read_text(encoding="utf-8"))]
    out = ROOT / "art" / "events"
    out.mkdir(parents=True, exist_ok=True)
    for n in range(0, len(ids), 6):
        src = SHEETS / f"events_{n // 6}.png"
        if not src.exists():
            print("missing", src.name)
            continue
        im = Image.open(src).convert("RGB")
        cw, ch = im.width / 3, im.height / 2
        for i, id_ in enumerate(ids[n:n + 6]):
            cx, cy = i % 3, i // 3
            cell = im.crop((int(cx * cw) + 12, int(cy * ch) + 12, int((cx + 1) * cw) - 12, int((cy + 1) * ch) - 12))
            cell.resize((384, 384), Image.LANCZOS).save(out / f"{id_}.png")


def gifts():
    """gifts_N -> art/gifts/gift_<k>.png: the faces offered to a winner, six square portraits per sheet."""
    out = ROOT / "art" / "gifts"
    out.mkdir(parents=True, exist_ok=True)
    k = 0
    for src in sorted(SHEETS.glob("gifts_*.png"), key=lambda p: int(p.stem.split("_")[1])):
        im = Image.open(src).convert("RGB")
        cw, ch = im.width / 3, im.height / 2
        for i in range(6):
            cx, cy = i % 3, i // 3
            cell = im.crop((int(cx * cw) + 12, int(cy * ch) + 12, int((cx + 1) * cw) - 12, int((cy + 1) * ch) - 12))
            cell.resize((384, 384), Image.LANCZOS).save(out / f"gift_{k}.png")
            k += 1


def frames(sheet="frames", suffix=""):
    """frames -> card_mask/card_face; frames_<house> -> card_mask_<house>/card_face_<house>."""
    src = SHEETS / f"{sheet}.png"
    if not src.exists():
        return
    im = key(Image.open(src))
    out = ROOT / "art" / "ui"
    out.mkdir(parents=True, exist_ok=True)
    half = im.width // 2
    for name, part in (("card_mask", im.crop((0, 0, half, im.height))), ("card_face", im.crop((half, 0, im.width, im.height)))):
        trim(part, 0).resize((300, 420), Image.LANCZOS).save(out / f"{name}{suffix}.png")


def scenes():
    out = ROOT / "art" / "bg"
    out.mkdir(parents=True, exist_ok=True)
    for src in list(SHEETS.glob("bg_*.png")) + [SHEETS / "host.png"]:
        if not src.exists():
            continue
        im = Image.open(src).convert("RGB")
        w = 512 if src.stem == "host" else 720
        im.resize((w, int(im.height * w / im.width)), Image.LANCZOS).save(out / f"{src.stem}.jpg", quality=88)


def splash():
    """The boot splash: art/splash.png, 720 wide; its flat edge is application/boot_splash/bg_color."""
    src = SHEETS / "splash.png"
    if src.exists():
        im = Image.open(src).convert("RGB")
        im.resize((720, round(im.height * 720 / im.width)), Image.LANCZOS).save(ROOT / "art" / "splash.png")


KIT = {"kit_0": (2, 3, [("btn_ivory", 72), ("btn_teal", 72), ("btn_rose", 72), ("ribbon", 72), ("wood_wide", 96), ("oval", 64)]),
       "kit_btn": (2, 2, [("btn_grand", 96), ("btn_grand_teal", 96), ("btn_round", 96), ("well", 64)]),
       "kit_card": (3, 2, [("lbl_mask", 48), ("lbl_face", 48), ("lbl_nf", 48), ("title_mask", 64), ("title_face", 64), ("lbl_type", 40)]),
       "kit_1": (3, 2, [("parchment", 380), ("wood_tall", 380), ("frame", 300), ("medal_teal", 128), ("medal_red", 128), ("baize", 200)])}


def kit():
    """Interface parts: each is trimmed and scaled to a fixed height so the 9-slice margins in ui.gd hold."""
    out = ROOT / "art" / "ui"
    out.mkdir(parents=True, exist_ok=True)
    for name, (cols, rows, items) in KIT.items():
        src = SHEETS / f"{name}.png"
        if not src.exists():
            continue
        im = key(Image.open(src))
        cw, ch = im.width / cols, im.height / rows
        for i, (id_, h) in enumerate(items):
            cx, cy = i % cols, i // cols
            cell = trim(im.crop((int(cx * cw), int(cy * ch), int((cx + 1) * cw), int((cy + 1) * ch))), 0)
            cell = cell.resize((max(1, round(cell.width * h / cell.height)), h), Image.LANCZOS)
            cell.save(out / f"{id_}.png")
            print(id_, cell.size)


def main():
    kit()
    events()
    gifts()
    cards()
    cards("face", "_f")
    for n, ids in enumerate(FOES):
        grid(f"foes_{n}", 3, 2, ids, ROOT / "art" / "foes", 420)
    grid("people", 3, 2, PEOPLE, ROOT / "art" / "foes", 420)
    grid("crew", 4, 2, CREW, ROOT / "art" / "crew", 300)
    relic_ids = [r["id"] for r in json.loads((ROOT / "data" / "relics.json").read_text(encoding="utf-8"))]
    grid("relics", 5, 3, relic_ids[:15], ROOT / "art" / "relics", 128)
    grid("relics2", 5, 3, relic_ids[15:30], ROOT / "art" / "relics", 128)
    grid("relics3", 3, 2, relic_ids[30:36], ROOT / "art" / "relics", 128)
    grid("icons", 6, 4, ICONS, ROOT / "art" / "icons", 96)
    grid("icons3", 3, 2, ICONS3, ROOT / "art" / "icons", 96)
    grid("icons2", 6, 4, ICONS2, ROOT / "art" / "icons", 96)
    if (SHEETS / "icons5.png").exists(): grid("icons5", 3, 2, ICONS5, ROOT / "art" / "icons", 96)
    if (SHEETS / "seals.png").exists(): grid("seals", 3, 2, SEALS, ROOT / "art" / "icons", 96)
    if (SHEETS / "icons4.png").exists(): grid("icons4", 3, 2, ICONS4, ROOT / "art" / "icons", 96)
    frames()
    for h in "hdgfpsz":
        frames(f"frames_{h}", f"_{h}")
    # the same guests without their guise: art/foes/<id>_bare.png
    for n, ids in enumerate(FOES):
        grid(f"bare_{n}", 3, 2, [f"{i}_bare" for i in ids], ROOT / "art" / "foes", 420)
    scenes()
    splash()
    print("done")


if __name__ == "__main__":
    main()
