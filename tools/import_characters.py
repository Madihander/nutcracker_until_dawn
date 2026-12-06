"""Персонажи из art_source/characters/ → ленты assets/sprites/<персонаж>/.
"""
import os
import sys
import zipfile

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
SRC = os.path.join(ROOT, "art_source", "characters")
DST = os.path.join(ROOT, "assets", "sprites")

# персонаж в игре -> папка (или zip без .zip) в art_source/characters
CHARACTERS = {
    "nutcracker": "nutcracker",
    "mouse": "mouse",
    "rifleman": "rifleman",
    "king": "king",
}

ANIM_NAMES: dict[str, str] = {}  # «папка анимации» -> «имя в игре», если слова из GUESS не подходят
GUESS = [("walk", "walk"), ("run", "walk"),
         ("slash", "slash"), ("swing", "slash"), ("attack", "slash"), ("shoot", "shoot"), ("blow", "shoot"),
         ("bite", "bite"), ("hurt", "hurt"), ("hit", "hurt"), ("death", "death"), ("die", "death"),
         ("fall", "death"), ("charge", "charge"), ("stun", "stunned"), ("summon", "summon"), ("roar", "summon")]

DIRS = {"south": "s", "south-east": "se", "east": "e", "north-east": "ne",
        "north": "n", "north-west": "nw", "west": "w", "south-west": "sw"}


def game_anim_name(source_name: str) -> str:
    if source_name in ANIM_NAMES:
        return ANIM_NAMES[source_name]
    low = source_name.lower()
    for key, name in GUESS:
        if key in low:
            return name
    return low.split("_")[0]


def source_dir(folder: str) -> str:
    path = os.path.join(SRC, folder)
    if not os.path.isdir(path) and os.path.isfile(path + ".zip"):
        with zipfile.ZipFile(path + ".zip") as z:
            z.extractall(path)
    if not os.path.isdir(path):
        raise SystemExit(f"Нет папки {path} (и zip рядом тоже нет)")
    return path


def pad(img: Image.Image, size: int) -> Image.Image:
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.alpha_composite(img, ((size - img.width) // 2, (size - img.height) // 2))
    return out


def import_character(char: str, folder: str) -> None:
    base = source_dir(folder)
    # кадры берутся прямо из папок: <состояние>/rotations/<направление>.png - стойка,
    # <состояние>/animations/<анимация>/<направление>/frame_*.png - анимация
    anims: dict[str, dict[str, list[str]]] = {}
    for state in sorted(os.listdir(base)):
        rot = os.path.join(base, state, "rotations")
        if os.path.isdir(rot):
            for f in sorted(os.listdir(rot)):
                direction = os.path.splitext(f)[0]
                if direction in DIRS:
                    anims.setdefault("idle", {})[direction] = [os.path.join(state, "rotations", f)]
        anim_root = os.path.join(base, state, "animations")
        if not os.path.isdir(anim_root):
            continue
        for anim in sorted(os.listdir(anim_root)):
            name = game_anim_name(anim)
            for direction in sorted(os.listdir(os.path.join(anim_root, anim))):
                frames = sorted(f for f in os.listdir(os.path.join(anim_root, anim, direction)) if f.endswith(".png"))
                if direction in DIRS and frames:
                    anims.setdefault(name, {})[direction] = [os.path.join(state, "animations", anim, direction, f) for f in frames]

    canvas = 0
    for per_dir in anims.values():
        for paths in per_dir.values():
            for p in paths:
                with Image.open(os.path.join(base, p)) as im:
                    canvas = max(canvas, im.width, im.height)

    out_dir = os.path.join(DST, char)
    os.makedirs(out_dir, exist_ok=True)
    report = []
    for name, per_dir in anims.items():
        for direction, paths in per_dir.items():
            strip = Image.new("RGBA", (canvas * len(paths), canvas), (0, 0, 0, 0))
            for i, p in enumerate(paths):
                with Image.open(os.path.join(base, p)) as im:
                    strip.alpha_composite(pad(im.convert("RGBA"), canvas), (i * canvas, 0))
            strip.save(os.path.join(out_dir, f"{char}_{name}_{DIRS[direction]}.png"))
        report.append(f"{name}: {len(next(iter(per_dir.values())))} кадр. x {len(per_dir)} направл.")
    print(f"{char} ({canvas}x{canvas}): " + "; ".join(report))


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    wanted = sys.argv[1:] or list(CHARACTERS)
    for c in wanted:
        import_character(c, CHARACTERS[c])
