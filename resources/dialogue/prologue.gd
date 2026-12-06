extends RefCounted
## Пролог. Реплика: speaker ("" - рассказчик), emotion 0–2, text, shake, sfx, event.

const LINES: Array[Dictionary] = [
	{"speaker": "", "text": "Полночь. Часы в гостиной бьют двенадцать.", "event": "clock_chime"},
	{"speaker": "king", "emotion": 0, "text": "Слышишь, деревяшка? Двенадцать ударов. Это мой час.", "sfx": "sfx_mouse_spawn"},
	{"speaker": "nutcracker", "emotion": 0, "text": "Мышиный король. Я ждал тебя."},
	{"speaker": "king", "emotion": 0, "text": "Отдай мне шкаф с игрушками, и так и быть, оставлю тебе твою челюсть."},
	{"speaker": "nutcracker", "emotion": 1, "text": "Пока я стою, ни одна мышь к шкафу не подойдёт.", "sfx": "sfx_sabre_swing"},
	{"speaker": "king", "emotion": 1, "text": "Пока стоишь?! Посмотрим, как ты устоишь на льду!", "shake": true, "sfx": "sfx_dialog_window_break"},
	{"speaker": "", "text": "Окно разлетается. В гостиную врывается метель.", "event": "window_breaks"},
	{"speaker": "king", "emotion": 0, "text": "Каждый час моих солдат будет больше. А в последний час я приду сам. Семь голов, семь корон.", "sfx": "sfx_king_summon"},
	{"speaker": "nutcracker", "emotion": 1, "text": "Тогда я срублю все семь. До рассвета."},
	{"speaker": "drosselmeyer", "emotion": 0, "text": "Держись, мой мальчик. Когда часы замолкнут, приходи ко мне: за орешки найдётся, чем помочь.", "event": "shop_glow"},
]
