"""Звуки-болванки в assets/audio/sfx/placeholder/."""
import math
import os
import random
import struct
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio", "sfx", "placeholder")
random.seed(7)


def env(n, attack=0.005, curve=3.0):
    a = max(1, int(attack * RATE))
    return [min(1.0, i / a) * (1.0 - i / n) ** curve for i in range(n)]


def tone(f0, f1, dur, shape="sine", vol=0.5, curve=2.0):
    n = int(dur * RATE)
    e = env(n, curve=curve)
    out, ph = [], 0.0
    for i in range(n):
        f = f0 + (f1 - f0) * i / n
        ph += 2 * math.pi * f / RATE
        if shape == "sine":
            s = math.sin(ph)
        elif shape == "square":
            s = 1.0 if math.sin(ph) > 0 else -1.0
        else:  # saw
            s = (ph / math.pi) % 2.0 - 1.0
        out.append(s * e[i] * vol)
    return out


def noise(dur, vol=0.5, smooth=0.0, curve=2.0):
    n = int(dur * RATE)
    e = env(n, curve=curve)
    out, prev = [], 0.0
    for i in range(n):
        prev = prev * smooth + random.uniform(-1, 1) * (1 - smooth)
        out.append(prev * e[i] * vol * (1 + smooth * 2))
    return out


def chime(f, dur, vol=0.4):
    a = tone(f, f, dur, vol=vol, curve=1.5)
    b = tone(f * 2.01, f * 2.01, dur * 0.7, vol=vol * 0.4, curve=2)
    c = tone(f * 3.0, f * 3.0, dur * 0.4, vol=vol * 0.2, curve=3)
    return mix(a, b, c)


def silence(dur):
    return [0.0] * int(dur * RATE)


def mix(*parts):
    n = max(len(p) for p in parts)
    return [sum(p[i] for p in parts if i < len(p)) for i in range(n)]


def seq(*parts):
    out = []
    for p in parts:
        out += p
    return out


def arp(freqs, step=0.08, dur=0.25, vol=0.35):
    out = []
    for i, f in enumerate(freqs):
        part = silence(step * i) + chime(f, dur, vol)
        out = mix(out, part) if out else part
    return out


SOUNDS = {
    # интерфейс и диалоги
    "sfx_ui_hover": lambda: tone(1200, 1200, 0.03, vol=0.2),
    "sfx_ui_click": lambda: tone(800, 600, 0.05, "square", 0.25),
    "sfx_ui_deny": lambda: seq(tone(140, 120, 0.07, "square", 0.3), silence(0.04), tone(120, 100, 0.08, "square", 0.3)),
    "sfx_ui_start": lambda: chime(392, 1.0, 0.5),
    "sfx_ui_pause": lambda: tone(600, 400, 0.08, "square", 0.2),
    "sfx_ui_unpause": lambda: tone(400, 600, 0.08, "square", 0.2),
    "sfx_voice_nutcracker": lambda: mix(noise(0.02, 0.4), tone(900, 700, 0.03, "square", 0.15)),
    "sfx_voice_king": lambda: tone(190, 140, 0.05, "saw", 0.3),
    "sfx_voice_drosselmeyer": lambda: tone(2200, 2000, 0.02, "square", 0.15),
    "sfx_dialog_next": lambda: tone(500, 450, 0.04, vol=0.3),
    "sfx_dialog_window_break": lambda: mix(noise(0.6, 0.6, curve=3), arp([2600, 3100, 2300, 3400], 0.04, 0.2, 0.2)),
    "sfx_dialog_skip": lambda: tone(200, 1200, 0.2, "saw", 0.2),
    # Щелкунчик
    "sfx_step_wood": lambda: tone(220, 180, 0.04, vol=0.35, curve=4),
    "sfx_step_snow": lambda: noise(0.06, 0.25, 0.6),
    "sfx_step_snow_deep": lambda: noise(0.1, 0.35, 0.8),
    "sfx_step_water": lambda: mix(tone(300, 150, 0.06, vol=0.25), noise(0.05, 0.1, 0.5)),
    "sfx_step_ice_slide": lambda: noise(0.5, 0.12, 0.1, curve=0.3),
    "sfx_sabre_swing": lambda: mix(noise(0.12, 0.25, 0.3), tone(900, 300, 0.1, vol=0.1)),
    "sfx_sabre_hit": lambda: mix(tone(160, 90, 0.1, vol=0.5), noise(0.08, 0.35, 0.4)),
    "sfx_player_hurt": lambda: mix(tone(420, 140, 0.16, "square", 0.3), noise(0.08, 0.3, 0.2)),
    "sfx_player_lowhp": lambda: seq(tone(80, 70, 0.1, vol=0.5), silence(0.12), tone(80, 70, 0.08, vol=0.35), silence(0.55)),
    "sfx_player_death": lambda: mix(noise(0.6, 0.4, 0.3), tone(300, 60, 0.6, "square", 0.25, 1)),
    "sfx_snow_scoop": lambda: noise(0.1, 0.35, 0.7),
    "sfx_repair_loop": lambda: seq(tone(620, 560, 0.03, "square", 0.25, 4), silence(0.22)),
    "sfx_repair_done": lambda: arp([880, 1320], 0.08, 0.3),
    "sfx_match_strike": lambda: noise(0.15, 0.4, 0.0),
    "sfx_snow_melt": lambda: noise(0.5, 0.3, 0.2, curve=1),
    "sfx_fire_burst": lambda: mix(noise(0.6, 0.35, 0.5, curve=1.5), tone(180, 90, 0.4, "saw", 0.15)),
    "sfx_mouse_ignite": lambda: mix(noise(0.25, 0.3, 0.3), tone(900, 1400, 0.15, "square", 0.12)),
    "sfx_player_dash": lambda: mix(noise(0.15, 0.3, 0.2), tone(300, 900, 0.12, vol=0.12)),
    # оружие
    "sfx_gun_pistol": lambda: mix(noise(0.06, 0.4, 0.5), tone(300, 120, 0.05, vol=0.3)),
    "sfx_gun_smg": lambda: mix(noise(0.04, 0.35, 0.5), tone(420, 200, 0.03, vol=0.2)),
    "sfx_gun_cannon": lambda: mix(tone(110, 50, 0.22, vol=0.6), noise(0.2, 0.4, 0.6)),
    "sfx_gun_launcher": lambda: mix(tone(160, 80, 0.15, vol=0.5), noise(0.08, 0.2, 0.7)),
    "sfx_snow_explosion": lambda: mix(noise(0.45, 0.5, 0.75, curve=2), tone(70, 40, 0.3, vol=0.5)),
    "sfx_gun_dragee": lambda: chime(1500 + random.randint(-80, 80), 0.08, 0.3),
    "sfx_gun_reload": lambda: seq(noise(0.08, 0.3, 0.6), tone(1000, 900, 0.03, "square", 0.2)),
    "sfx_gun_empty": lambda: tone(2000, 1800, 0.015, "square", 0.25),
    "sfx_gun_switch": lambda: tone(700, 900, 0.05, "square", 0.2),
    "sfx_snowball_hit": lambda: noise(0.05, 0.35, 0.7),
    "sfx_snowball_wall": lambda: noise(0.04, 0.25, 0.8),
    # снег и мир
    "sfx_snow_gust": lambda: noise(0.9, 0.25, 0.92, curve=0.8),
    "sfx_snow_drift": lambda: mix(tone(100, 60, 0.2, vol=0.4), noise(0.2, 0.3, 0.85)),
    "sfx_ice_freeze": lambda: arp([2000, 2600, 3200], 0.04, 0.25, 0.15),
    # мыши
    "sfx_mouse_spawn": lambda: seq(tone(1800, 2400, 0.07, vol=0.2), silence(0.04), tone(2000, 2600, 0.06, vol=0.18)),
    "sfx_mouse_bite": lambda: mix(noise(0.05, 0.3, 0.3), tone(1500, 1200, 0.04, "square", 0.12)),
    "sfx_mouse_gnaw": lambda: seq(noise(0.04, 0.25, 0.4), silence(0.06), noise(0.04, 0.2, 0.4), silence(0.16)),
    "sfx_mouse_hurt": lambda: tone(2300, 1800, 0.06, "square", 0.15),
    "sfx_mouse_death": lambda: mix(tone(2600, 900, 0.12, "square", 0.15), noise(0.1, 0.2, 0.6)),
    "sfx_mouse_wall_hit": lambda: mix(tone(180, 90, 0.08, vol=0.45), noise(0.05, 0.2, 0.5)),
    "sfx_rifleman_shoot": lambda: mix(tone(600, 250, 0.07, vol=0.3), noise(0.04, 0.15, 0.3)),
    "sfx_seed_hit": lambda: tone(900, 600, 0.04, "square", 0.2),
    # шкаф
    "sfx_cabinet_hit": lambda: chime(2500, 0.07, 0.15),
    "sfx_cabinet_crack": lambda: mix(noise(0.3, 0.45, 0.0, curve=3), arp([2800, 3300], 0.03, 0.15, 0.15)),
    "sfx_cabinet_alarm": lambda: seq(chime(1320, 0.18, 0.3), chime(1320, 0.25, 0.3)),
    "sfx_cabinet_destroyed": lambda: mix(noise(0.9, 0.55, 0.0, curve=2), arp([3000, 2500, 3500, 2200, 2800], 0.06, 0.3, 0.15)),
    # орешки, магазин, часы
    "sfx_nut_drop": lambda: tone(700, 500, 0.03, vol=0.3, curve=4),
    "sfx_nut_pickup": lambda: tone(1300, 1700, 0.05, vol=0.25),
    "sfx_nut_vanish": lambda: tone(800, 400, 0.05, vol=0.1),
    "sfx_shop_open": lambda: arp([523, 659, 784, 1046], 0.07, 0.3),
    "sfx_shop_buy": lambda: arp([1046, 1318], 0.05, 0.25),
    "sfx_shop_close": lambda: arp([784, 659, 523], 0.06, 0.2),
    "sfx_clock_chime": lambda: chime(392, 1.1, 0.5),
    "sfx_wave_clear": lambda: arp([523, 659, 784, 1046], 0.09, 0.5),
    "sfx_break_countdown": lambda: tone(1500, 1500, 0.03, "square", 0.2, 4),
    "sfx_slipper_appear": lambda: arp([1046, 1318, 1568, 2093], 0.05, 0.3, 0.25),
    "sfx_slipper_explode": lambda: mix(noise(0.5, 0.5, 0.6), arp([1568, 2093, 2637], 0.04, 0.4, 0.2)),
    "sfx_defeat": lambda: tone(400, 90, 1.2, "square", 0.25, 0.8),
    # Мышиный король
    "sfx_king_roar": lambda: mix(tone(95, 70, 0.9, "saw", 0.4, 1), noise(0.9, 0.2, 0.7, 1)),
    "sfx_king_summon": lambda: seq(tone(1600, 2600, 0.1, "square", 0.15), tone(1700, 2800, 0.1, "square", 0.15), tone(1800, 3000, 0.12, "square", 0.15)),
    "sfx_king_charge": lambda: seq(*[seq(tone(90, 60, 0.07, vol=0.5), silence(0.18 - k * 0.04)) for k in range(4)]),
    "sfx_king_stun": lambda: mix(tone(80, 50, 0.3, vol=0.6), arp([1500, 1800, 1500, 1800], 0.08, 0.15, 0.15)),
    "sfx_king_head_off": lambda: mix(tone(130, 70, 0.15, vol=0.6), seq(silence(0.1), chime(1800, 0.4, 0.3))),
    "sfx_king_rage": lambda: tone(120, 220, 0.6, "saw", 0.35, 1),
    "sfx_king_death": lambda: mix(tone(220, 40, 1.3, "saw", 0.35, 1), noise(1.0, 0.2, 0.6, 1)),
    "sfx_krakatuk": lambda: arp([1318, 1568, 2093, 2637, 3136], 0.06, 0.5, 0.2),
    "sfx_dawn": lambda: arp([523, 659, 784, 1046, 1318, 1568], 0.12, 0.9, 0.3),
    "sfx_coal_roar": lambda: mix(noise(1.2, 0.45, 0.8, 1), tone(70, 110, 1.2, "saw", 0.25, 1)),
}


def write(name, samples):
    os.makedirs(OUT, exist_ok=True)
    peak = max(1e-6, max(abs(s) for s in samples))
    gain = min(1.0, 0.9 / peak)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * gain)) * 32767)) for s in samples))


if __name__ == "__main__":
    for key, fn in SOUNDS.items():
        write(key, fn())
    print(f"Готово: {len(SOUNDS)} WAV в {os.path.abspath(OUT)}")
