"""Арт из art_source/ → assets/: режет листы, подгоняет размер и палитру.
"""
from __future__ import annotations

import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art_source")
A = os.path.join(ROOT, "assets")

FILES = {
    "weapons": "weapons/weapons.png",
    "sabre": "weapons/sabre.png",
    "shop_icons": "icons/shop_icons.png",
    "hud": "ui/hud_icons.png",
    "slots": "ui/slots.png",
    "shop_panel": "ui/shop_panel.png",
    "tree": "furniture/tree.png",
    "piano": "furniture/piano.png",
    "bookcase": "furniture/bookcase.png",
    "ornament": "furniture/ornament.png",
    "toys": "furniture/toys.png",
    "gifts": "furniture/gifts.png",
    "fireplace": "furniture/fireplace.png",
    "window": "furniture/window.png",
    "books": "furniture/books.png",
    "castle": "furniture/castle.png",
    "sofa": "furniture/sofa.png",
    "armchair": "furniture/armchair.png",
    "chair": "furniture/chair.png",
    "cabinet": "furniture/cabinet.png",
    "clock": "furniture/clock.png",
    "chest": "furniture/chest.png",
    "wall_objects": "furniture/wall_objects.png",
    "furniture_set": "furniture/furniture_set.png",
    "floor_walls": "tiles/floor_walls.png",
}


# ---------------------------------------------------------------- базовые операции
def load(key: str) -> Image.Image:
    name = FILES.get(key, key)
    return Image.open(os.path.join(SRC, name)).convert("RGBA")


def save(img: Image.Image, rel: str) -> None:
    path = os.path.join(A, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    print(f"  {rel:42s} {img.width}x{img.height}")


def crop_alpha(img: Image.Image) -> Image.Image:
    box = img.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    return img.crop(box) if box else img


def palette_of(img: Image.Image) -> np.ndarray:
    a = np.asarray(img)
    px = a[a[..., 3] > 128][:, :3]
    return np.unique(px, axis=0).astype(np.int32)


def snap(img: Image.Image, pal: np.ndarray) -> Image.Image:
    """Свести цвета в палитру исходника, альфу - в 0/255."""
    a = np.asarray(img).astype(np.int32).copy()
    mask = a[..., 3] > 110
    px = a[mask][:, :3]
    out = np.zeros_like(a)
    if len(px):
        best = np.empty(len(px), dtype=np.int64)
        for i in range(0, len(px), 4096):  # кусками, чтобы не съесть память
            d = ((px[i:i + 4096, None, :] - pal[None, :, :]) ** 2).sum(-1)
            best[i:i + 4096] = d.argmin(1)
        out[mask, :3] = pal[best]
        out[mask, 3] = 255
    return Image.fromarray(out.astype(np.uint8), "RGBA")


def resize(img: Image.Image, size: tuple[int, int]) -> Image.Image:
    """Уменьшение - с усреднением и возвратом в палитру; увеличение - ближайший сосед."""
    w, h = size
    if w >= img.width and h >= img.height:
        return img.resize((w, h), Image.NEAREST)
    pal = palette_of(img)
    # премультипликация, чтобы прозрачный фон не темнил края
    a = np.asarray(img).astype(np.float32) / 255.0
    pre = a.copy()
    pre[..., :3] *= a[..., 3:4]
    small = np.stack([
        np.asarray(Image.fromarray((pre[..., c] * 255).astype(np.uint8)).resize((w, h), Image.LANCZOS)).astype(np.float32) / 255.0
        for c in range(4)
    ], -1)
    alpha = np.clip(small[..., 3:4], 1e-4, 1.0)
    rgb = np.clip(small[..., :3] / alpha, 0, 1)
    res = np.concatenate([rgb, small[..., 3:4]], -1)
    return snap(Image.fromarray((res * 255).astype(np.uint8), "RGBA"), pal)


def fit_width(img: Image.Image, w: int) -> Image.Image:
    return resize(img, (w, max(1, round(img.height * w / img.width))))


def fit_box(img: Image.Image, w: int, h: int) -> Image.Image:
    k = min(w / img.width, h / img.height)
    return resize(img, (max(1, round(img.width * k)), max(1, round(img.height * k))))


def canvas(img: Image.Image, w: int, h: int, align: str = "center") -> Image.Image:
    c = Image.new("RGBA", (w, h))
    x = (w - img.width) // 2
    y = (h - img.height) // 2 if align == "center" else h - img.height
    c.alpha_composite(img, (x, y)) if x >= 0 and y >= 0 else c.paste(img, (x, y), img)
    return c


def strip(frames: list[Image.Image], align: str = "center") -> Image.Image:
    w = max(f.width for f in frames)
    h = max(f.height for f in frames)
    out = Image.new("RGBA", (w * len(frames), h))
    for i, f in enumerate(frames):
        out.alpha_composite(canvas(f, w, h, align), (i * w, 0))
    return out


def objects(img: Image.Image, cols: int, rows: int = 1, min_px: int = 3) -> dict[tuple[int, int], Image.Image]:
    """Лист → объекты: связные области раскладываются по ячейкам сетки cols×rows по центру масс."""
    a = np.asarray(img)
    lab, n = ndimage.label(a[..., 3] > 8, structure=np.ones((3, 3)))
    cw, ch = img.width / cols, img.height / rows
    masks: dict[tuple[int, int], np.ndarray] = {}
    for i, (sy, sx) in enumerate(ndimage.find_objects(lab), start=1):
        m = lab == i
        if m.sum() < min_px:
            continue
        cy, cx = ndimage.center_of_mass(m)
        key = (int(cx // cw), int(cy // ch))
        masks[key] = masks.get(key, np.zeros_like(m)) | m
    out = {}
    for key, m in masks.items():
        b = a.copy()
        b[~m] = 0
        out[key] = crop_alpha(Image.fromarray(b, "RGBA"))
    return out


def brighten(img: Image.Image, k: float) -> Image.Image:
    a = np.asarray(img).astype(np.float32)
    a[..., :3] = np.clip(a[..., :3] * k, 0, 255)
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def nine_shrink(img: Image.Image, w: int, h: int, corner: int, flat_center: bool = False) -> Image.Image:
    """Уменьшить рамку как 9-slice: углы как есть, края и середина подгоняются."""
    c = corner
    W, H = img.size
    out = Image.new("RGBA", (w, h))
    cut = lambda x0, y0, x1, y1: img.crop((x0, y0, x1, y1))
    # середина
    mid = cut(c, c, W - c, H - c)
    if flat_center:
        arr = np.asarray(mid).reshape(-1, 4)
        arr = arr[arr[:, 3] > 128]
        col = tuple(int(v) for v in np.median(arr, 0)) if len(arr) else (0, 0, 0, 0)
        out.paste(Image.new("RGBA", (w - 2 * c, h - 2 * c), col), (c, c))
    else:
        out.paste(mid.crop((0, 0, w - 2 * c, h - 2 * c)) if mid.width >= w - 2 * c and mid.height >= h - 2 * c
                  else mid.resize((w - 2 * c, h - 2 * c), Image.NEAREST), (c, c))
    # края - берём кусок из середины края (он однородный) нужной длины
    def edge(box, size):
        e = cut(*box)
        return e.resize(size, Image.NEAREST)
    mx0, my0 = W // 2 - (w - 2 * c) // 2, H // 2 - (h - 2 * c) // 2
    top = img.crop((max(c, mx0), 0, max(c, mx0) + w - 2 * c, c)) if W - 2 * c >= w - 2 * c else edge((c, 0, W - c, c), (w - 2 * c, c))
    bot = img.crop((max(c, mx0), H - c, max(c, mx0) + w - 2 * c, H)) if W - 2 * c >= w - 2 * c else edge((c, H - c, W - c, H), (w - 2 * c, c))
    lef = img.crop((0, max(c, my0), c, max(c, my0) + h - 2 * c)) if H - 2 * c >= h - 2 * c else edge((0, c, c, H - c), (c, h - 2 * c))
    rig = img.crop((W - c, max(c, my0), W, max(c, my0) + h - 2 * c)) if H - 2 * c >= h - 2 * c else edge((W - c, c, W, H - c), (c, h - 2 * c))
    out.paste(top, (c, 0))
    out.paste(bot, (c, h - c))
    out.paste(lef, (0, c))
    out.paste(rig, (w - c, c))
    for (x0, y0), (x1, y1) in [((0, 0), (0, 0)), ((W - c, 0), (w - c, 0)), ((0, H - c), (0, h - c)), ((W - c, H - c), (w - c, h - c))]:
        out.paste(cut(x0, y0, x0 + c, y0 + c), (x1, y1))
    return out


# ---------------------------------------------------------------- оружие и иконки
def weapons() -> None:
    print("оружие (в руке; нарисовано по диагонали вверх-вправо, код поворачивает на 45°)")
    sheet = objects(load("weapons"), 6)
    names = ["sabre_big", "snow_pistol", "snow_smg", "snow_cannon", "snow_launcher", "dragee_cannon"]
    for i, name in enumerate(names[1:], start=1):
        save(sheet[(i, 0)], f"sprites/weapons/weapon_{name}.png")
    save(crop_alpha(load("sabre")), "sprites/weapons/weapon_sabre.png")

    print("иконки оружия в магазине")
    icons = objects(load("shop_icons"), 6)
    for i, name in enumerate(["sabre", "snow_pistol", "snow_smg", "snow_cannon", "snow_launcher", "dragee_cannon"]):
        ic = icons[(i, 0)]
        ic = crop_alpha(ic.crop((2, 2, ic.width - 2, ic.height - 2)))  # своя рамка не нужна: её рисует слот
        save(canvas(fit_box(ic, 30, 30), 32, 32), f"ui/icons/icon_{name}.png")
        if name == "sabre":
            save(canvas(brighten(fit_box(ic, 30, 30), 1.25), 32, 32), "ui/icons/icon_sharp_sabre.png")

    print("иконки улучшений (16 → 32)")
    for src, dst in [("big_magazine", "big_magazine"), ("cabinet_repair", "cabinet_repair"), ("dragees_x20", "dragees"),
                     ("fast_feet", "fast_feet"), ("matches_x3", "matches"), ("snow_mine", "snow_mine"),
                     ("sturdy_wood", "sturdy_wood"), ("wood_varnish", "wood_varnish")]:
        img = load(f"icons/{src}.png")
        save(img.resize((32, 32), Image.NEAREST), f"ui/icons/icon_{dst}.png")
    save(load("items/matchbox.png").resize((32, 32), Image.NEAREST), "ui/icons/icon_matchbox.png")
    mine = load("icons/snow_mine.png")
    pack = Image.new("RGBA", (32, 32))
    for x, y in [(8, 0), (0, 15), (16, 15)]:
        pack.alpha_composite(mine, (x, y))
    save(pack, "ui/icons/icon_mine_pack.png")


def items() -> None:
    print("предметы на полу")
    save(crop_alpha(load("items/crown.png")), "sprites/items/crown.png")
    save(crop_alpha(load("items/matchbox.png")), "sprites/items/matchbox.png")
    save(crop_alpha(load("items/dragee_box.png")), "sprites/items/dragee_box.png")
    nut = fit_box(crop_alpha(load("items/walnut.png")), 11, 11)
    save(strip([nut, nut]), "sprites/items/nut.png")
    kr = crop_alpha(load("items/krakatuk.png"))
    save(strip([brighten(kr, k) for k in (1.0, 1.12, 1.25, 1.12)]), "sprites/items/krakatuk.png")
    sl = crop_alpha(load("items/slipper.png"))
    save(strip([sl, brighten(sl, 1.3)]), "sprites/items/slipper.png")
    mine = crop_alpha(load("icons/snow_mine.png"))
    armed = np.asarray(mine).astype(np.float32)
    armed[..., 0] = np.clip(armed[..., 0] * 1.5 + 40, 0, 255)  # мигает красным, когда взведена
    armed[..., 1:3] *= 0.7
    save(strip([mine, Image.fromarray(armed.astype(np.uint8), "RGBA")]), "sprites/items/snow_mine.png")


def hud() -> None:
    print("HUD")
    cells = objects(load("hud"), 6, 3)
    hearts = [fit_box(cells[(i, 0)], 12, 10) for i in range(3)]
    save(strip(hearts), "ui/hud/heart.png")
    save(canvas(cells[(0, 0)], 32, 32), "ui/icons/icon_heart.png")
    save(fit_box(cells[(3, 0)], 16, 16), "ui/hud/cabinet_icon.png")
    clock = fit_box(cells[(1, 1)], 24, 24)
    save(strip([clock] * 5), "ui/hud/clock_icon.png")
    save(fit_box(crop_alpha(load("items/walnut.png")), 12, 12), "ui/hud/nut_icon.png")
    save(fit_box(cells[(1, 2)], 12, 12), "ui/hud/match_icon.png")
    save(fit_box(cells[(2, 2)], 10, 10), "ui/hud/ammo_icon.png")
    save(fit_box(cells[(4, 2)], 12, 12), "ui/hud/mouse_icon.png")
    cross = cells[(5, 2)]
    save(strip([fit_box(cross, 15, 15), fit_box(cross, 12, 12)]), "ui/hud/crosshair.png")


def ui() -> None:
    print("интерфейс")
    sheet = load("slots")
    top = objects(sheet.crop((0, 0, 256, 84)), 3)
    save(strip([nine_shrink(top[(i, 0)], 36, 36, 8) for i in range(3)]), "ui/slot.png")
    btn = objects(sheet.crop((0, 90, 256, 128)), 3, min_px=40)
    save(strip([nine_shrink(btn[(i, 0)], 64, 16, 5, flat_center=True) for i in range(3)]), "ui/button.png")
    dial = objects(load("shop_panel"), 3, 3)[(1, 2)]
    save(fit_box(dial, 40, 40), "ui/shop_dial.png")


# ---------------------------------------------------------------- мебель и карта
def props() -> None:
    print("мебель гостиной: родной размер арта (не растягиваем), площадь на карте подогнана под ширину")
    tree = crop_alpha(load("tree"))
    tree = fit_width(tree, 112)
    a = np.asarray(tree).astype(np.float32)
    warm = (a[..., 0] > 200) & (a[..., 1] > 140) & (a[..., 2] < 140) & (a[..., 3] > 0)
    b = a.copy()
    b[warm, 1] *= 0.8  # второй кадр: огоньки свечей чуть оранжевее
    save(strip([tree, Image.fromarray(b.astype(np.uint8), "RGBA")], "bottom"), "props/tree.png")
    save(load("gifts"), "props/gifts.png")
    save(load("toys"), "props/toys.png")
    save(crop_alpha(load("ornament")), "props/ornament.png")
    save(fit_width(crop_alpha(load("castle")), 96), "props/toy_castle.png")
    save(fit_width(crop_alpha(load("piano")), 96), "props/piano.png")  # 99 → 96 = 6 клеток
    bc = crop_alpha(load("bookcase"))
    save(canvas(bc, 48, bc.height), "props/bookcase.png")  # 45 px → холст 48 = 3 клетки
    save(load("books"), "props/books_stack.png")
    save(load("chair"), "props/chair.png")
    save(load("armchair").transpose(Image.FLIP_LEFT_RIGHT), "props/armchair.png")  # лицом к камину (вправо)
    save(fit_width(crop_alpha(load("chest")), 48), "props/toy_chest.png")  # 51 → 48 = 3 клетки

    sofa = load("sofa")
    arr = np.asarray(sofa).copy()
    arr[:, :30] = 0  # по бокам дорисовались бра - убираем
    arr[:, 322:] = 0
    # под диваном запечена серая тень с бликами - на нашем паркете она чужая, убираем
    f = arr.astype(np.int32)
    lum = f[..., :3].mean(-1)
    sat = f[..., :3].max(-1) - f[..., :3].min(-1)
    low = np.zeros(lum.shape, bool)
    low[100:] = True
    shadow = low & (sat < 28) & (((lum > 40) & (lum < 100)) | (lum > 190))
    arr[shadow] = 0
    sofa = crop_alpha(Image.fromarray(arr, "RGBA"))
    save(canvas(sofa, 272, sofa.height), "props/sofa.png")  # 266 px → холст 272 = 17 клеток

    # стол: вырезаем из листа «furniture set» по контуру (стулья и диван рядом касаются стола)
    from PIL import ImageDraw
    sheet = load("furniture_set")
    mask = Image.new("L", sheet.size, 0)
    ImageDraw.Draw(mask).polygon([(27, 110), (60, 98), (80, 90), (82, 60), (102, 60), (116, 72), (142, 72),
                                  (143, 90), (200, 112), (200, 150), (186, 174), (165, 172), (140, 160),
                                  (118, 166), (118, 206), (97, 206), (97, 166), (60, 151), (57, 160),
                                  (39, 158), (38, 133), (27, 128)], fill=255)
    t = np.asarray(sheet).copy()
    t[np.asarray(mask) == 0] = 0
    lab, n = ndimage.label(t[..., 3] > 8, structure=np.ones((3, 3)))
    sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
    for i, size in enumerate(sizes, start=1):
        if size < 40:
            t[lab == i] = 0
    t = np.asarray(fit_width(crop_alpha(Image.fromarray(t, "RGBA")), 96)).copy()  # 6 клеток
    lab, n = ndimage.label(t[..., 3] > 8, structure=np.ones((3, 3)))
    big = np.argmax(ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))) + 1
    t[(lab != big) & (lab > 0)] = 0  # остатки соседних стульев и дивана
    save(crop_alpha(Image.fromarray(t, "RGBA")), "props/table.png")

    # окно: 4 кадра по 128, берём 3 (занавески колышутся)
    win = objects(load("window"), 4)
    save(strip([win[(i, 0)] for i in range(3)], "bottom"), "props/window.png")

    # норка: две арки из плинтуса, кадр 2 - глаза другие
    wall = load("wall_objects")
    holes = [crop_alpha(wall.crop((48, 88, 90, 115))), crop_alpha(wall.crop((144, 88, 186, 115)))]
    save(strip([fit_width(h, 24) for h in holes], "bottom"), "props/mouse_hole.png")

    # сервант: 5 состояний, берём 4 (целый → пустой и разбитый)
    # шкафы на листе касаются друг друга, поэтому режем ровными колонками по 256/5
    sheet = load("cabinet")
    cab = [crop_alpha(sheet.crop((round(i * 51.2), 0, round((i + 1) * 51.2), sheet.height))) for i in range(5)]
    save(strip([cab[i] for i in (0, 2, 3, 4)], "bottom"), "props/cabinet.png")

    # часы: 0 - обычные, 1–3 - светятся, маятник качается (влево, центр, вправо)
    clocks = objects(load("clock"), 4)
    lit = clocks[(3, 0)]
    frames = []
    for i in (1, 0, 1, 2):
        c = canvas(clocks[(i, 0)], lit.width, lit.height)
        if len(frames):
            glow = np.asarray(lit).copy()
            glow[np.asarray(c)[..., 3] > 0] = 0
            g = Image.fromarray(glow, "RGBA")
            g.alpha_composite(c)
            c = g
        frames.append(c)
    save(strip(frames, "bottom"), "props/clock.png")

    # камин: 3 кадра огня, ширина 32 (как площадь у стены)
    sheet = load("fireplace")
    fire = [crop_alpha(sheet.crop((round(i * 128 / 3), 0, round((i + 1) * 128 / 3), sheet.height))) for i in range(3)]
    save(strip([fit_width(f, 32) for f in fire], "bottom"), "props/fireplace.png")


def tiles() -> None:
    print("тайлы: пол, стены, пол под мебелью (строки 0, 6, 7 tileset.png), снег/вода/лёд - из tiles/, если есть")
    src = load("floor_walls")
    old = Image.open(os.path.join(A, "tiles", "tileset.png")).convert("RGBA")
    ts = Image.new("RGBA", (64, 128))
    ts.paste(old.crop((0, 0, 64, 112)), (0, 0))
    # паркет: клетки 30×44 разделены серыми линиями; режем 16×16 из каждой клетки
    for i in range(4):
        x0 = i * 32 + 7
        piece = src.crop((x0, 6 + (i % 2) * 18, x0 + 16, 22 + (i % 2) * 18))
        piece = brighten(piece, 1.25 if i == 0 else 1.1)  # чуть светлее исходника; клетка 0 темнее остальных - подтягиваем сильнее
        ts.paste(piece, (i * 16, 0))
        ts.paste(piece, (i * 16, 112))  # строка 7 (под мебелью) - тот же паркет, без тени
    for i in range(4):
        x0 = (i % 2) * 32 + (i // 2) * 14
        ts.paste(src.crop((x0, 84, x0 + 16, 100)), (i * 16, 96))
    snow_tiles(ts)
    save(ts, "tiles/tileset.png")


# Снег, вода и лёд (строки 1–5). Файлы кладутся в art_source/tiles/ под этими
# именами. Каждый файл - либо лента 64×16 (4 тайла),
# либо квадрат 64×64 (или 128/256, уменьшается) - тогда из него берутся 4 тайла по диагонали.
# Пурпурный фон становится прозрачным. Нет файла - в строке остаётся болванка.
SNOW_TILES = {"snow1": 1, "snow2": 2, "snow3": 3, "water": 4, "ice": 5}


def snow_tiles(ts: Image.Image) -> None:
    for name, row in SNOW_TILES.items():
        path = os.path.join(SRC, "tiles", name + ".png")
        if not os.path.exists(path):
            continue
        img = Image.open(path).convert("RGBA")
        px = np.array(img)
        magenta = (px[..., 0] > 200) & (px[..., 1] < 60) & (px[..., 2] > 200)
        px[magenta, 3] = 0
        img = Image.fromarray(px)
        if img.size == (64, 16):
            tiles4 = [img.crop((i * 16, 0, i * 16 + 16, 16)) for i in range(4)]
        elif img.width == img.height and img.width % 64 == 0:
            img = img.resize((64, 64), Image.NEAREST)
            tiles4 = [img.crop((i * 16, i * 16, i * 16 + 16, i * 16 + 16)) for i in range(4)]
        else:
            print(f"  {name}.png: размер {img.size} - нужен 64×16 или квадрат 64/128/256, пропускаю")
            continue
        ts.paste(Image.new("RGBA", (64, 16)), (0, row * 16))
        for i, t in enumerate(tiles4):
            ts.paste(t, (i * 16, row * 16))
        print(f"  {name}.png → строка {row}")


def remove_light_background(img: Image.Image) -> Image.Image:
    """Светлый фон-«шахматка» (белый и светло-серый), связанный с краем картинки, - в прозрачность."""
    px = np.array(img.convert("RGBA"))
    rgb = px[..., :3].astype(np.int16)
    light = (rgb.min(axis=2) > 195) & (rgb.max(axis=2) - rgb.min(axis=2) < 30)
    labels, _ = ndimage.label(light)
    edge = set(np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))) - {0}
    px[np.isin(labels, list(edge)), 3] = 0
    return Image.fromarray(px, "RGBA")


def remove_border_background(img: Image.Image, tol: int = 14) -> Image.Image:
    """Фон-«шахматка» любого цвета: цвета с края картинки и всё, что на них похоже и связано
    с краем, - в прозрачность. Предмет должен быть обведён контуром (у нас - тёмным)."""
    px = np.array(img.convert("RGBA"))
    rgb = px[..., :3].astype(np.int16)
    border = np.concatenate([rgb[0], rgb[-1], rgb[:, 0], rgb[:, -1]])
    colors = np.unique(border, axis=0)
    dist = np.min(np.abs(rgb[:, :, None, :] - colors[None, None, :, :]).max(axis=3), axis=2)
    labels, _ = ndimage.label(dist <= tol)
    edge = set(np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))) - {0}
    px[np.isin(labels, list(edge)), 3] = 0
    # одиночные пиксели фона, оторванные от края, - тоже убрать
    islands, n = ndimage.label(px[..., 3] > 0)
    sizes = ndimage.sum(np.ones(islands.shape), islands, range(1, n + 1))
    px[np.isin(islands, [i + 1 for i, sz in enumerate(sizes) if sz < 6]), 3] = 0
    return Image.fromarray(px, "RGBA")


def christmas() -> None:
    print("рождественские предметы")
    # мишка: нарисован на светлом фоне; площадь на карте 2×2 клетки
    bear = crop_alpha(remove_light_background(load("furniture/teddy_bear.png")))
    save(fit_width(bear, 32), "props/teddy_bear.png")
    # домбра: нарисована на тёмной «шахматке», лежит по диагонали; площадь на карте 3×2 клетки
    dombra = crop_alpha(remove_border_background(load("furniture/dombra.png")))
    save(fit_width(dombra, 48), "props/dombra.png")


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8")
    weapons()
    items()
    hud()
    ui()
    props()
    christmas()
    tiles()


if __name__ == "__main__":
    main()
