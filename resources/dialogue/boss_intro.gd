extends RefCounted
## Появление Мышиного короля в последний час ночи.

const LINES: Array[Dictionary] = [
	{"speaker": "", "text": "Часы бьют снова. Последний час ночи.", "event": "clock_chime"},
	{"speaker": "king", "emotion": 1, "text": "Слышишь бой, деревяшка? Я обещал прийти сам.", "shake": true, "sfx": "sfx_king_roar"},
	{"speaker": "nutcracker", "emotion": 1, "text": "А я обещал срубить семь голов."},
]
