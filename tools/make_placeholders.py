"""Картинки-болванки для недостающего арта."""
import math
import os
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")

# Цвета болванок (временные, не из итоговой палитры)
GREEN = (60, 200, 100, 255)
GREEN_D = (30, 120, 60, 255)
RED = (220, 60, 60, 255)
ORANGE = (240, 150, 40, 255)
PURPLE = (150, 70, 200, 255)
PURPLE_D = (90, 40, 130, 255)
YELLOW = (255, 210, 63, 255)
WHITE = (240, 244, 255, 255)
SNOW = (184, 200, 232, 255)
SNOW_D = (127, 147, 194, 255)
ICE = (143, 224, 255, 255)
WATER = (63, 167, 214, 255)
BROWN = (110, 66, 40, 255)
BROWN_L = (176, 122, 74, 255)
GREY = (120, 120, 130, 255)
DARK = (21, 26, 46, 255)
FLOOR = (51, 64, 107, 255)
FLOOR_D = (34, 42, 69, 255)
PINK = (217, 112, 122, 255)
BLUE = (70, 110, 220, 255)
CYAN = (60, 200, 220, 255)
TEAL = (40, 150, 140, 255)
NAVY = (50, 60, 160, 255)
MAGENTA = (230, 80, 190, 255)
STEEL = (192, 198, 212, 255)
FIRE = (242, 139, 48, 255)


def save(img, *path):
    full = os.path.join(ROOT, *path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    img.save(full)
    return full


def strip(w, h, n, draw_frame, dots=True):
    """Горизонтальная лента из n кадров w×h. draw_frame(d, ox, i) рисует кадр i со сдвигом ox."""
    img = Image.new("RGBA", (w * n, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for i in range(n):
        ox = i * w
        draw_frame(d, ox, i)
        if dots and w >= 16 and n > 1:
            for k in range(i + 1):
                d.point((ox + 1 + k * 2, 0), fill=YELLOW)
    return img


def circle(d, cx, cy, r, fill, outline=None):
    d.ellipse((cx - r, cy - r, cx + r - 1, cy + r - 1), fill=fill, outline=outline)


def tri_right(d, ox, oy, w, h, fill, pad=1, shift=0):
    d.polygon([(ox + pad + shift, oy + pad), (ox + pad + shift, oy + h - pad - 1),
               (ox + w - pad - 1 + shift, oy + h // 2)], fill=fill)


def rotated_tri(d, cx, cy, size, angle_deg, fill):
    a = math.radians(angle_deg)
    pts = []
    for ang, rad in ((0, size), (140, size), (220, size)):
        t = a + math.radians(ang)
        pts.append((cx + rad * math.cos(t), cy + rad * math.sin(t)))
    d.polygon(pts, fill=fill)


# ---------------------------------------------------------------- Щелкунчик 24×24
def nutcracker():
    S = 24

    def body(d, ox, col=GREEN, dx=0, dy=0, r=10):
        cx, cy = ox + 12 + dx, 12 + dy
        circle(d, cx, cy, r, col, GREEN_D)
        d.polygon([(cx + r - 3, cy - 2), (cx + r - 3, cy + 1), (cx + r + 1, cy)], fill=WHITE)  # «нос» вправо

    anims = {
        "idle": (2, lambda d, ox, i: body(d, ox, r=10 + i * 0)),
        "walk": (4, lambda d, ox, i: (
            d.rectangle((ox + 14 + (3 if i == 0 else -3 if i == 2 else 0), 2, ox + 16 + (3 if i == 0 else -3 if i == 2 else 0), 4), fill=DARK),
            d.rectangle((ox + 14 + (-3 if i == 0 else 3 if i == 2 else 0), 19, ox + 16 + (-3 if i == 0 else 3 if i == 2 else 0), 21), fill=DARK),
            body(d, ox, dy=-1 if i in (1, 3) else 0))),
        "slash": (3, lambda d, ox, i: (body(d, ox), d.arc((ox + 2, 1, ox + 23, 22), [-150, -60, 20][i], [-90, 40, 80][i], fill=WHITE, width=2))),
        "shoot": (2, lambda d, ox, i: (body(d, ox, dx=-i), d.line((ox + 12, 12, ox + 23 - i * 2, 12), fill=YELLOW, width=2))),
        "scoop": (3, lambda d, ox, i: (body(d, ox), circle(d, ox + 19, 12, [0, 3, 2][i], SNOW) if i else None)),
        "throw": (3, lambda d, ox, i: (body(d, ox), circle(d, ox + [6, 14, 22][i], [18, 18, 12][i], 2, FIRE))),
        "repair": (2, lambda d, ox, i: (body(d, ox), d.rectangle((ox + 18, 6 + i * 6, ox + 22, 9 + i * 6), fill=BROWN_L))),
        "hurt": (1, lambda d, ox, i: body(d, ox, col=RED, dx=-2)),
        "death": (4, lambda d, ox, i: (
            body(d, ox, col=[GREEN, GREEN_D, GREY, (0, 0, 0, 0)][i], r=[10, 9, 8, 1][i]),
            [d.point((ox + x, y), fill=GREY) for x, y in ((4, 5), (19, 7), (6, 19), (17, 18), (12, 3))] if i == 3 else None)),
    }
    for name, (n, fn) in anims.items():
        save(strip(S, S, n, fn), "sprites", "nutcracker", f"nutcracker_{name}.png")


# ---------------------------------------------------------------- мышь и стрелок 16×16
def mice():
    S = 16

    def mouse(d, ox, col=RED, shift=0, tail_up=True):
        d.line((ox, 8, ox + 3, 8 + (-2 if tail_up else 2)), fill=PINK)
        tri_right(d, ox, 0, S, S, col, pad=2, shift=shift)

    save(strip(S, S, 4, lambda d, ox, i: mouse(d, ox, shift=1 if i % 2 == 0 else 0, tail_up=i < 2)), "sprites", "mouse", "mouse_run.png")
    save(strip(S, S, 2, lambda d, ox, i: (mouse(d, ox, shift=-1 + i * 2), d.point((ox + 15, 8), fill=WHITE) if i else None)), "sprites", "mouse", "mouse_bite.png")
    save(strip(S, S, 2, lambda d, ox, i: rotated_tri(d, ox + 8, 8, 6, [20, -25][i], RED)), "sprites", "mouse", "mouse_slide.png")
    save(strip(S, S, 3, lambda d, ox, i: (
        mouse(d, ox, col=GREY) if i == 0 else
        [circle(d, ox + x, y, 2, BROWN_L) for x, y in ((5, 5), (10, 6), (7, 10), (11, 11))] if i == 1 else
        d.rectangle((ox + 6, 6, ox + 9, 9), fill=GREY))), "sprites", "mouse", "mouse_death.png")

    def rifleman(d, ox, col=ORANGE, dy=0, pipe=True):
        tri_right(d, ox, dy, S, S, col, pad=3)
        if pipe:
            d.line((ox + 9, 8 + dy, ox + 15, 8 + dy), fill=BROWN_L, width=1)

    save(strip(S, S, 4, lambda d, ox, i: rifleman(d, ox, dy=-1 if i in (1, 3) else 0)), "sprites", "rifleman", "rifleman_walk.png")
    save(strip(S, S, 3, lambda d, ox, i: (rifleman(d, ox), circle(d, ox + 15, 8, 2, WHITE) if i == 2 else None,
                                          circle(d, ox + 6, 8, 3, (255, 190, 90, 255)) if i == 1 else None)), "sprites", "rifleman", "rifleman_shoot.png")
    save(strip(S, S, 3, lambda d, ox, i: (
        rifleman(d, ox, col=GREY, pipe=False) if i == 0 else
        [circle(d, ox + x, y, 2, BROWN_L) for x, y in ((5, 5), (10, 6), (8, 11))] if i == 1 else
        d.line((ox + 4, 12, ox + 11, 12), fill=BROWN_L))), "sprites", "rifleman", "rifleman_death.png")


# ---------------------------------------------------------------- Мышиный король 64×64, голова 16×16
def king():
    S = 64
    stumps = [(int(40 + 18 * math.cos(math.radians(a))), int(32 + 18 * math.sin(math.radians(a)))) for a in (-75, -50, -25, 0, 25, 50, 75)]

    def body(d, ox, col=PURPLE, shift=0, grow=0):
        d.polygon([(ox + 4 - grow + shift, 6 - grow), (ox + 4 - grow + shift, 57 + grow), (ox + 52 + shift, 32)], fill=col)
        for x, y in stumps:
            circle(d, ox + x + shift, y, 3, PURPLE_D)

    save(strip(S, S, 4, lambda d, ox, i: body(d, ox, shift=[0, 1, 0, -1][i])), "sprites", "king", "king_walk.png")
    save(strip(S, S, 2, lambda d, ox, i: (body(d, ox, shift=4), [d.line((ox + 2, y, ox + 8, y), fill=SNOW_D) for y in (20 + i * 4, 40 - i * 4)])), "sprites", "king", "king_charge.png")
    save(strip(S, S, 2, lambda d, ox, i: (body(d, ox, col=PURPLE_D), [circle(d, ox + 32 + int(14 * math.cos(math.radians(a + i * 45))), 32 + int(14 * math.sin(math.radians(a + i * 45))), 2, YELLOW) for a in (0, 120, 240)])), "sprites", "king", "king_stunned.png")
    save(strip(S, S, 2, lambda d, ox, i: body(d, ox, grow=4 - i * 4)), "sprites", "king", "king_summon.png")
    save(strip(S, S, 4, lambda d, ox, i: (
        body(d, ox, col=[PURPLE, PURPLE_D, GREY, GREY][i], shift=-i * 2) if i < 2 else
        [circle(d, ox + x, y, 4, BROWN_L) for x, y in ((20, 20), (36, 28), (24, 40), (42, 44))] if i == 2 else
        d.rectangle((ox + 10, 24, ox + 50, 40), fill=PURPLE_D))), "sprites", "king", "king_death.png")

    H = 16

    def head(d, ox, col=PURPLE, dx=0, mouth=False):
        circle(d, ox + 8 + dx, 9, 6, col, PURPLE_D)
        d.rectangle((ox + 5 + dx, 1, ox + 10 + dx, 3), fill=YELLOW)  # корона
        if mouth:
            d.point((ox + 14 + dx, 9), fill=WHITE)

    save(strip(H, H, 4, lambda d, ox, i: head(d, ox, dx=[0, 0, 1, 0][i], mouth=i == 2)), "sprites", "king", "king_head.png")
    save(strip(H, H, 4, lambda d, ox, i: (
        head(d, ox, col=GREY) if i == 0 else
        circle(d, ox + 8, 9, 5, BROWN_L) if i == 1 else None,
        d.rectangle((ox + 6, 7, ox + 9, 11), fill=PURPLE_D) if i >= 2 else None,
        d.rectangle((ox + 11, 12 - (i > 1) * 0, ox + 14, 14), fill=YELLOW) if i >= 2 else d.rectangle((ox + 5, 0 if i else 1, ox + 10, 2 if i else 3), fill=YELLOW))),
        "sprites", "king", "king_head_off.png")


# ---------------------------------------------------------------- портреты 96×96, сова
def portraits():
    for key, col in (("nutcracker", GREEN), ("king", PURPLE), ("drosselmeyer", NAVY)):
        def fr(d, ox, i, col=col):
            d.rectangle((ox, 0, ox + 95, 95), fill=DARK)
            circle(d, ox + 48, 52, 30, col)
            # эмоции: 0 нейтрально, 1 решительно/злобно, 2 ранен/побеждён
            ey = [44, 42, 48][i]
            d.rectangle((ox + 36, ey, ox + 40, ey + 3), fill=WHITE)
            d.rectangle((ox + 56, ey, ox + 60, ey + 3), fill=WHITE)
            if i == 1:
                d.line((ox + 34, ey - 4, ox + 42, ey - 1), fill=WHITE, width=2)
                d.line((ox + 62, ey - 4, ox + 54, ey - 1), fill=WHITE, width=2)
            mouth = [(ox + 40, 64, ox + 56, 66), (ox + 38, 62, ox + 58, 68), (ox + 42, 68, ox + 54, 70)][i]
            d.rectangle(mouth, fill=WHITE)
        save(strip(96, 96, 3, fr), "portraits", f"portrait_{key}.png")
    save(strip(16, 16, 2, lambda d, ox, i: (circle(d, ox + 8, 9, 6, BROWN), d.rectangle((ox + 5, 7, ox + 6, 8 - i), fill=YELLOW), d.rectangle((ox + 9, 7, ox + 10, 8 - i), fill=YELLOW))), "props", "owl.png")


# ---------------------------------------------------------------- тайлы 16×16
def tiles():
    T = 16
    rows = [
        ("floor", lambda d, x, y, v: (d.rectangle((x, y, x + 15, y + 15), fill=FLOOR), d.line((x, y + 4 * (v + 1) % 16, x + 15, y + 4 * (v + 1) % 16), fill=FLOOR_D))),
        ("snow1", lambda d, x, y, v: [d.point((x + (3 * k + v * 5) % 16, y + (7 * k + v) % 16), fill=SNOW) for k in range(14)]),
        ("snow2", lambda d, x, y, v: (d.rounded_rectangle((x + 1, y + 1, x + 14, y + 14), 4, fill=SNOW), d.point((x + 4 + v, y + 4), fill=WHITE))),
        ("snow3", lambda d, x, y, v: (d.rounded_rectangle((x, y, x + 15, y + 15), 6, fill=SNOW_D), d.rounded_rectangle((x + 1, y + 1, x + 13, y + 12), 5, fill=WHITE))),
        ("water", lambda d, x, y, v: (d.rounded_rectangle((x + 1, y + 1, x + 14, y + 14), 5, fill=WATER), d.line((x + 4, y + 6 + v, x + 9, y + 6 + v), fill=ICE))),
        ("ice", lambda d, x, y, v: (d.rectangle((x, y, x + 15, y + 15), fill=ICE), d.line((x + 2 + v, y + 13, x + 13, y + 2 + v), fill=WHITE))),
        ("wall", lambda d, x, y, v: (d.rectangle((x, y, x + 15, y + 15), fill=BROWN, outline=(11, 14, 26, 255)), d.line((x + 1, y + 1, x + 14, y + 1), fill=BROWN_L), d.line((x + 1, y + 5 + v * 2, x + 14, y + 5 + v * 2), fill=(90, 52, 32, 255)))),
        ("furniture", lambda d, x, y, v: (d.rectangle((x, y, x + 15, y + 15), fill=FLOOR_D), d.line((x, y + 4 * (v + 1) % 16, x + 15, y + 4 * (v + 1) % 16), fill=(11, 14, 26, 255)))),
    ]
    img = Image.new("RGBA", (T * 4, T * len(rows)), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for r, (_, fn) in enumerate(rows):
        for v in range(4):
            fn(d, v * T, r * T, v)
    save(img, "tiles", "tileset.png")
    with open(os.path.join(ROOT, "tiles", "tileset.txt"), "w", encoding="utf-8") as f:
        f.write("tileset.png: тайлы 16x16, 4 варианта в строке.\n")
        for r, (name, _) in enumerate(rows):
            f.write(f"строка {r}: {name}\n")


# ---------------------------------------------------------------- предметы окружения
def props():
    cab_cols = [(60, 140, 220, 255), (220, 200, 60, 255), (230, 120, 40, 255), (200, 50, 50, 255)]
    save(strip(48, 32, 4, lambda d, ox, i: (d.rectangle((ox + 1, 1, ox + 46, 30), fill=BROWN, outline=DARK),
                                            d.rectangle((ox + 5, 5, ox + 42, 26), fill=cab_cols[i]))), "props", "cabinet.png")
    save(strip(24, 48, 4, lambda d, ox, i: (
        d.rectangle((ox + 2, 2, ox + 21, 45), fill=(255, 243, 176, 255) if i >= 2 else (0, 0, 0, 0)),
        d.rectangle((ox + 4, 4, ox + 19, 43), fill=(90, 20, 32, 255)),
        circle(d, ox + 12, 12, 6, YELLOW),
        d.line((ox + 12, 22, ox + 12 + (-3 if i % 2 == 0 else 3), 36), fill=YELLOW))), "props", "clock.png")
    save(strip(64, 64, 2, lambda d, ox, i: (circle(d, ox + 32, 32, 30, (61, 122, 58, 255)), circle(d, ox + 32, 32, 18, (31, 74, 44, 255)),
                                            circle(d, ox + 32, 32, 3, YELLOW),
                                            [circle(d, ox + 32 + int(22 * math.cos(math.radians(a))), 32 + int(22 * math.sin(math.radians(a))), 1 + (i + k) % 2, FIRE) for k, a in enumerate(range(0, 360, 45))])), "props", "tree.png")
    table = Image.new("RGBA", (96, 64), (0, 0, 0, 0))
    ImageDraw.Draw(table).rectangle((0, 0, 95, 63), fill=BROWN_L, outline=BROWN)
    save(table, "props", "table.png")
    shadow = Image.new("RGBA", (96, 64), (11, 14, 26, 160))
    save(shadow, "props", "table_shadow.png")
    sofa = Image.new("RGBA", (96, 40), (0, 0, 0, 0))
    ImageDraw.Draw(sofa).rounded_rectangle((0, 0, 95, 39), 6, fill=(51, 64, 107, 255), outline=DARK)
    save(sofa, "props", "sofa.png")
    chair = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    ImageDraw.Draw(chair).rectangle((1, 1, 14, 14), fill=BROWN, outline=DARK)
    save(chair, "props", "chair.png")
    clutter = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    cd = ImageDraw.Draw(clutter)
    cd.rectangle((1, 1, 7, 7), fill=RED); cd.rectangle((8, 6, 14, 12), fill=BLUE); cd.rectangle((3, 9, 8, 14), fill=YELLOW)
    save(clutter, "props", "clutter.png")
    save(strip(32, 64, 3, lambda d, ox, i: (d.rectangle((ox, 0, ox + 31, 63), fill=(79, 95, 148, 255)),
                                            d.rectangle((ox + 6, 14 - i * 2, ox + 25, 50), fill=FIRE),
                                            d.rectangle((ox + 11, 24 - i * 2, ox + 20, 46), fill=YELLOW))), "props", "fireplace.png")
    save(strip(64, 16, 3, lambda d, ox, i: (d.rectangle((ox, 0, ox + 63, 15), fill=ICE, outline=DARK),
                                            [d.point((ox + (11 * k + i * 4) % 64, (5 * k + i * 3) % 16), fill=WHITE) for k in range(10)])), "props", "window.png")
    save(strip(16, 16, 2, lambda d, ox, i: (d.ellipse((ox + 2, 2, ox + 13, 15), fill=(11, 14, 26, 255), outline=BROWN_L),
                                            [d.point((ox + x, 9), fill=RED) for x in (5, 7, 9, 11)] if i else None)), "props", "mouse_hole.png")



# ---------------------------------------------------------------- гостиная (scenes/levels/living_room.tscn)
def living_room_props():
    """Мебель новой карты. Размер картинки = площадь на полу в клетках 16 px (вид сверху-болванка).
    Настоящий арт в ¾ может быть выше: низ картинки - передний край мебели (offset в сцене)."""
    def box(w, h, fill, label, round_=False):
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        if round_:
            d.ellipse((0, 0, w - 1, h - 1), fill=fill, outline=DARK)
        else:
            d.rounded_rectangle((0, 0, w - 1, h - 1), 3, fill=fill, outline=DARK)
        d.text((4, h // 2 - 5), label, fill=DARK)
        return img

    save(box(96, 96, (150, 150, 170, 255), "CASTLE", True), "props", "toy_castle.png")
    save(box(80, 80, (176, 122, 74, 255), "HORSE", True), "props", "rocking_horse.png")
    save(box(144, 96, (30, 30, 40, 255), "PIANO"), "props", "piano.png")
    save(box(64, 32, (110, 66, 40, 255), "BOOKCASE"), "props", "bookcase.png")
    save(box(32, 32, (130, 80, 50, 255), "BOOK"), "props", "books_stack.png")
    save(box(32, 32, (200, 50, 50, 255), "GIFT"), "props", "gifts.png")
    save(box(32, 32, (240, 150, 40, 255), "TOYS"), "props", "toys.png")
    save(box(32, 32, (120, 40, 60, 255), "ARM"), "props", "armchair.png")
    save(box(80, 32, (160, 100, 60, 255), "CHEST"), "props", "toy_chest.png")
    save(box(96, 24, (90, 20, 32, 255), "PAINTING"), "props", "wall_painting.png")
    orn = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    circle(ImageDraw.Draw(orn), 6, 6, 5, RED, YELLOW)
    save(orn, "props", "ornament.png")



# Рождественские мелочи для гостиной.
# Размер = площадь на полу; низ картинки - передний край. Если файл уже есть (пришёл настоящий
# арт), болванка его не трогает. Отдельный запуск из папки tools:
#   python -c "import make_placeholders as m; m.christmas_props()"
CHRISTMAS_PROPS = [  # файл, ширина, высота, цвет, подпись, круглая
    ("small_table", 64, 48, (150, 96, 60, 255), "TABLE", False),
    ("sled", 48, 32, (170, 40, 40, 255), "SLED", False),
    ("toy_drum", 32, 32, (200, 60, 60, 255), "DRUM", True),
    ("toy_train", 48, 32, (40, 110, 70, 255), "TRAIN", False),
    ("gingerbread_house", 32, 32, (190, 120, 60, 255), "GINGR", False),
    ("teddy_bear", 32, 32, (150, 100, 60, 255), "BEAR", True),
    ("nut_basket", 32, 32, (170, 130, 70, 255), "NUTS", True),
    ("music_box", 32, 32, (120, 60, 140, 255), "MUSIC", False),
    ("dombra", 48, 32, (176, 122, 74, 255), "DOMBRA", False),
]


def christmas_props():
    for name, w, h, fill, label, round_ in CHRISTMAS_PROPS:
        if os.path.exists(os.path.join(ROOT, "props", name + ".png")):
            continue
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        if round_:
            d.ellipse((1, 1, w - 2, h - 2), fill=fill, outline=DARK)
        else:
            d.rounded_rectangle((0, 2, w - 1, h - 1), 3, fill=fill, outline=DARK)
        d.line((3, 4, w - 4, 4), fill=YELLOW)  # золотая кромка, чтобы отличать от старых болванок
        d.text((3, h // 2 - 5), label, fill=WHITE)
        save(img, "props", name + ".png")



SEED_ROWS = [  # семечка стрелка, смотрит вправо: светлый контур, тёмное тело, полоска
    "..WWWWW...",
    ".WDDDDDWW.",
    "WDLLLLLDDW",
    "WDDDDDDDDW",
    ".WDDDDDWW.",
    "..WWWWW...",
]


def seed():
    """Семечка мыши-стрелка: тёмная с полоской и светлым контуром, чтобы читалась на паркете."""
    colors = {"W": (255, 243, 176, 255), "D": (44, 43, 51, 255), "L": (138, 133, 148, 255)}
    img = Image.new("RGBA", (len(SEED_ROWS[0]), len(SEED_ROWS)), (0, 0, 0, 0))
    for y, row in enumerate(SEED_ROWS):
        for x, ch in enumerate(row):
            if ch in colors:
                img.putpixel((x, y), colors[ch])
    return img


def coal_icon():
    """Иконка «Карагандинского угля» (пасхалка, магазин): кучка угля с рыжим жаром."""
    path = os.path.join(ROOT, "ui", "icons", "icon_karaganda_coal.png")
    if os.path.exists(path):
        return
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for box, col in [((4, 14, 18, 27), (44, 43, 51, 255)), ((13, 9, 28, 24), (32, 31, 38, 255)),
                     ((9, 19, 25, 29), (55, 52, 62, 255))]:
        d.polygon([(box[0], (box[1] + box[3]) // 2), ((box[0] + box[2]) // 2, box[1]), (box[2], (box[1] + box[3]) // 2 - 2),
                   (box[2] - 2, box[3]), (box[0] + 2, box[3])], fill=col, outline=DARK)
    for x, y in [(12, 22), (18, 15), (21, 24), (8, 20)]:
        d.point((x, y), fill=FIRE)
        d.point((x + 1, y), fill=YELLOW)
    d.line((15, 12, 17, 11), fill=(138, 133, 148, 255))  # блик
    save(img, "ui", "icons", "icon_karaganda_coal.png")


# ---------------------------------------------------------------- оружие
WEAPONS = [  # имя, ширина, высота, цвет, буква для иконки
    ("sabre", 16, 4, STEEL, "S"),
    ("snow_pistol", 10, 6, BLUE, "P"),
    ("snow_smg", 14, 6, CYAN, "A"),
    ("snow_cannon", 16, 8, TEAL, "C"),
    ("snow_launcher", 16, 8, NAVY, "G"),
    ("dragee_cannon", 14, 8, MAGENTA, "D"),
]


def icon(letter, inner):
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, 31, 31), fill=DARK, outline=YELLOW)
    d.rectangle((6, 10, 25, 21), fill=inner)
    d.text((12, 10), letter, fill=DARK)
    return img


def weapons():
    for name, w, h, col, letter in WEAPONS:
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rectangle((0, 0, w - 1, h - 1), fill=col)
        d.rectangle((0, 0, 1, h - 1), fill=BROWN_L)  # рукоять слева, ствол смотрит вправо
        save(img, "sprites", "weapons", f"weapon_{name}.png")
        save(icon(letter, col), "ui", "icons", f"icon_{name}.png")
    for name, letter, col in (("sharp_sabre", "+D", STEEL), ("sturdy_wood", "+H", RED), ("fast_feet", "+S", GREEN),
                              ("big_magazine", "+M", SNOW), ("wood_varnish", "HP", YELLOW), ("cabinet_repair", "CR", BLUE),
                              ("matches", "x3", FIRE), ("dragees", "20", MAGENTA), ("snow_mine", "M", WHITE),
                              ("heart", "+1", RED), ("cabinet_armor", "CA", BROWN_L), ("matchbox", "x8", FIRE),
                              ("hot_flame", "F+", YELLOW), ("mine_pack", "M4", SNOW)):
        save(icon(letter, col), "ui", "icons", f"icon_{name}.png")


# ---------------------------------------------------------------- подбираемое и снаряды
def items():
    def single(w, h, fn):
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        fn(ImageDraw.Draw(img))
        return img

    save(strip(8, 8, 2, lambda d, ox, i: (circle(d, ox + 4, 4, 4, BROWN), d.point((ox + 2 + i * 3, 2), fill=YELLOW))), "sprites", "items", "nut.png")
    save(single(8, 8, lambda d: (d.rectangle((0, 2, 7, 7), fill=BROWN_L), d.rectangle((5, 0, 6, 2), fill=RED))), "sprites", "items", "matchbox.png")
    save(strip(16, 16, 2, lambda d, ox, i: (circle(d, ox + 8, 8, 8, (255, 243, 176, 255)) if i else None, d.ellipse((ox + 3, 5, ox + 12, 10), fill=RED))), "sprites", "items", "slipper.png")
    save(strip(16, 16, 4, lambda d, ox, i: (circle(d, ox + 8, 8, 5 + (i % 2) * 2, (255, 243, 176, 255)), circle(d, ox + 8, 8, 5, YELLOW))), "sprites", "items", "krakatuk.png")
    save(single(8, 8, lambda d: d.polygon([(0, 7), (0, 2), (2, 4), (4, 1), (6, 4), (7, 2), (7, 7)], fill=YELLOW)), "sprites", "items", "crown.png")
    save(single(8, 8, lambda d: (d.rectangle((0, 2, 7, 7), fill=WHITE), d.point((2, 1), fill=RED), d.point((4, 1), fill=YELLOW), d.point((6, 1), fill=GREEN))), "sprites", "items", "dragee_box.png")

    save(single(6, 6, lambda d: circle(d, 3, 3, 3, WHITE)), "sprites", "projectiles", "snowball.png")
    save(single(4, 4, lambda d: circle(d, 2, 2, 2, SNOW)), "sprites", "projectiles", "snow_pellet.png")
    save(single(8, 8, lambda d: circle(d, 4, 4, 4, SNOW_D, WHITE)), "sprites", "projectiles", "snow_grenade.png")
    save(strip(4, 4, 4, lambda d, ox, i: circle(d, ox + 2, 2, 2, [RED, YELLOW, GREEN, ICE][i])), "sprites", "projectiles", "dragee_pellet.png")
    save(seed(), "sprites", "projectiles", "seed.png")
    save(single(6, 2, lambda d: (d.line((0, 0, 3, 0), fill=BROWN_L), d.rectangle((4, 0, 5, 1), fill=FIRE))), "sprites", "projectiles", "match.png")
    save(strip(12, 12, 2, lambda d, ox, i: (circle(d, ox + 6, 6, 6, STEEL), d.point((ox + 6, 6), fill=RED if i else DARK))), "sprites", "items", "snow_mine.png")


# ---------------------------------------------------------------- эффекты: расходящиеся кольца
def fx():
    def ring_fx(size, n, col, fade_col):
        def fr(d, ox, i):
            t = (i + 1) / n
            r = max(1, int(size / 2 * t))
            c = size // 2
            d.ellipse((ox + c - r, c - r, ox + c + r - 1, c + r - 1), outline=col if t < 0.7 else fade_col, width=max(1, size // 16))
        return strip(size, size, n, fr, dots=size >= 32)

    save(ring_fx(16, 4, WHITE, SNOW_D), "fx", "fx_snow_hit.png")
    save(ring_fx(48, 6, WHITE, SNOW_D), "fx", "fx_snow_explosion.png")
    save(ring_fx(96, 6, YELLOW, PINK), "fx", "fx_slipper_explosion.png")
    save(ring_fx(32, 5, FIRE, WHITE), "fx", "fx_melt.png")
    save(ring_fx(16, 3, WATER, ICE), "fx", "fx_freeze.png")
    save(ring_fx(16, 3, YELLOW, WHITE), "fx", "fx_sabre_spark.png")
    save(ring_fx(16, 3, GREY, GREY), "fx", "fx_spawn_dust.png")

    # взмах сабли: дуга ~100°, смотрит вправо, 3 кадра (растёт и гаснет)
    def slash(d, ox, i):
        c = 16
        for k, r in enumerate((13, 12, 11)):
            col = [WHITE, STEEL, SNOW_D][min(2, i + k // 2)]
            d.arc((ox + c - r, c - r, ox + c + r, c + r), -50 + i * 10, 50 - (2 - i) * 10, fill=col, width=1)
    save(strip(32, 32, 3, slash, dots=False), "fx", "fx_slash.png")

    # пятно огня от спички: 4 кадра, языки пламени пляшут (растягивается кодом под радиус)
    def fire(d, ox, i):
        for k in range(5):
            x = ox + 4 + k * 6
            h = 8 + ((i + k) % 3) * 4
            d.polygon([(x - 3, 26), (x + 3, 26), (x, 26 - h)], fill=FIRE)
            d.polygon([(x - 1, 26), (x + 1, 26), (x, 26 - h // 2)], fill=YELLOW)
        d.ellipse((ox + 2, 22, ox + 29, 29), outline=(242, 139, 48, 160))
    save(strip(32, 32, 4, fire, dots=False), "fx", "fx_fire.png")


# ---------------------------------------------------------------- интерфейс
def ui():
    save(strip(9, 8, 3, lambda d, ox, i: (
        d.polygon([(ox + 4, 7), (ox, 3), (ox, 1), (ox + 2, 0), (ox + 4, 2), (ox + 6, 0), (ox + 8, 1), (ox + 8, 3)], fill=[RED, RED, DARK][i], outline=(11, 14, 26, 255)),
        d.rectangle((ox + 5, 0, ox + 8, 6), fill=DARK) if i == 1 else None), dots=False), "ui", "hud", "heart.png")
    for name, w, h, fn in (
        ("cabinet_icon", 12, 12, lambda d: (d.rectangle((0, 0, 11, 11), fill=BROWN), d.rectangle((2, 2, 9, 9), fill=BLUE))),
        ("hp_bar_frame", 64, 8, lambda d: d.rectangle((0, 0, 63, 7), fill=DARK, outline=YELLOW)),
        ("hp_bar_fill", 64, 8, lambda d: d.rectangle((1, 1, 62, 6), fill=WATER)),
        ("nut_icon", 10, 10, lambda d: circle(d, 5, 5, 5, BROWN)),
        ("match_icon", 10, 10, lambda d: (d.line((2, 9, 7, 2), fill=BROWN_L), d.rectangle((7, 1, 8, 2), fill=RED))),
        ("ammo_icon", 8, 8, lambda d: circle(d, 4, 4, 4, WHITE)),
        ("mouse_icon", 10, 10, lambda d: tri_right(d, 0, 0, 10, 10, RED, pad=1)),
    ):
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        fn(ImageDraw.Draw(img))
        save(img, "ui", "hud", f"{name}.png")
    save(strip(24, 24, 5, lambda d, ox, i: (circle(d, ox + 12, 12, 11, WHITE, YELLOW),
                                            d.line((ox + 12, 12, ox + 12 + int(7 * math.sin(math.radians(30 * i))), 12 - int(7 * math.cos(math.radians(30 * i)))), fill=DARK, width=2)), dots=False),
         "ui", "hud", "clock_icon.png")
    save(strip(11, 11, 2, lambda d, ox, i: (d.line((ox + 5, i, ox + 5, 10 - i), fill=WHITE), d.line((ox + i, 5, ox + 10 - i, 5), fill=WHITE)), dots=False), "ui", "hud", "crosshair.png")

    def panel(w, h, fill, border):
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rectangle((0, 0, w - 1, h - 1), fill=fill, outline=border)
        d.rectangle((2, 2, w - 3, h - 3), outline=border)
        return img

    # Рамки окон - 9-slice (см. UIStyle.*_MARGIN): маленькая картинка, углы 16×16 с «шестерёнкой»
    def slice_panel(w, h, fill, border, corner=16):
        img = panel(w, h, fill, border)
        d = ImageDraw.Draw(img)
        for cx, cy in ((corner // 2, corner // 2), (w - corner // 2 - 1, corner // 2),
                       (corner // 2, h - corner // 2 - 1), (w - corner // 2 - 1, h - corner // 2 - 1)):
            circle(d, cx, cy, 5, border)
            circle(d, cx, cy, 2, fill)
        return img

    save(slice_panel(96, 48, DARK, YELLOW), "ui", "dialogue_box.png")
    save(panel(80, 16, DARK, YELLOW), "ui", "nameplate.png")
    save(slice_panel(96, 96, (59, 36, 24, 255), YELLOW), "ui", "shop_panel.png")
    frame = panel(100, 100, (0, 0, 0, 0), YELLOW)
    ImageDraw.Draw(frame).rectangle((2, 2, 97, 97), fill=(11, 14, 26, 255), outline=YELLOW)
    save(frame, "ui", "portrait_frame.png")
    save(strip(8, 8, 2, lambda d, ox, i: d.polygon([(ox + 1, 2 + i), (ox + 6, 2 + i), (ox + 3, 6 + i)], fill=YELLOW), dots=False), "ui", "next_arrow.png")
    dial = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    circle(ImageDraw.Draw(dial), 16, 16, 14, (255, 243, 176, 255), YELLOW)
    ImageDraw.Draw(dial).line((16, 16, 16, 7), fill=DARK, width=2)
    ImageDraw.Draw(dial).line((16, 16, 22, 16), fill=DARK, width=1)
    save(dial, "ui", "shop_dial.png")
    save(strip(36, 36, 3, lambda d, ox, i: d.rectangle((ox, 0, ox + 35, 35), fill=DARK, outline=[STEEL, YELLOW, GREY][i], width=2), dots=False), "ui", "slot.png")
    save(strip(64, 16, 3, lambda d, ox, i: d.rectangle((ox, i == 2, ox + 63, 15), fill=[FLOOR, (79, 95, 148, 255), FLOOR_D][i], outline=YELLOW), dots=False), "ui", "button.png")
    save(title_placeholder(), "ui", "title_screen.png")


def title_placeholder():
    """Заставка-болванка: если уже есть настоящие спрайты - Щелкунчик против Короля, крупно."""
    title = Image.new("RGBA", (640, 360), DARK)
    td = ImageDraw.Draw(title)
    for y in range(200, 360):  # пол гостиной уходит в темноту
        t = (y - 200) / 160
        td.line((0, y, 639, y), fill=tuple(int(DARK[i] + (FLOOR[i] - DARK[i]) * t) for i in range(3)) + (255,))
    nut = os.path.join(ROOT, "sprites", "nutcracker", "nutcracker_idle_se.png")
    king = os.path.join(ROOT, "sprites", "king", "king_idle_sw.png")
    if os.path.exists(nut) and os.path.exists(king):
        k = Image.open(king).convert("RGBA")
        k = k.resize((k.width * 3, k.height * 3), Image.NEAREST)
        title.alpha_composite(k, (330, 70))
        n = Image.open(nut).convert("RGBA")
        n = n.resize((n.width * 5, n.height * 5), Image.NEAREST)
        title.alpha_composite(n, (90, 120))
    else:
        circle(td, 220, 250, 30, GREEN)
        tri_right(td, 330, 160, 160, 180, PURPLE)
    return title


if __name__ == "__main__":
    # Щелкунчик, мыши и Король теперь настоящие (tools/import_characters.py) - их болванки
    # больше не генерируем, иначе они затрут настоящий арт. Старые функции оставлены
    # на случай, если понадобится заглушка: python -c "import make_placeholders as m; m.king()".
    for fn in (portraits, tiles, props, living_room_props, christmas_props, coal_icon, weapons, items, fx, ui):
        fn()
    count = sum(len([f for f in fs if f.endswith(".png")]) for _, _, fs in os.walk(ROOT))
    print(f"Готово: {count} PNG в {os.path.abspath(ROOT)}")
