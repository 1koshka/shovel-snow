#!/usr/bin/env python3
"""Ищет в строках кода символы, которых может не быть в шрифтах Roblox.

На тесте с настоящим экраном 🪙, ✕ и ✓ показались пустыми квадратиками:
в шрифтах Roblox (Gotham, Fredoka) их нет, а эмодзи новее ~2019 года
Roblox не рисует. Разрешены ASCII, кириллица, немного типографики и
эмодзи из списка ниже (проверены или старые). Новый символ — сначала
убедиться, что он виден в игре, потом добавить в SAFE.

  python3 tools/check_glyphs.py      # код 0 — всё хорошо
"""
import glob
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

TYPO = set("«»—–·×№")
SAFE = set(
    "👥🐾📋♻🎵🥚❄🎯🔊🔇👑⚪🔵💜⭐🏆🎁✅🌟🎓🔒✨🛒🔥💰👇🎉🧪"
)
BANNED = {"🪙": "💰", "✕": "X", "✓": "без значка", "⬇": "👇", "→": "словами", "🟣": "💜", "🟡": "⭐"}


def check():
    problems = []
    for path in sorted(glob.glob(os.path.join(ROOT, "src", "**", "*.lua"), recursive=True)):
        for n, line in enumerate(open(path, encoding="utf-8"), 1):
            code = line.split("--", 1)[0]  # комментарии не показываются игроку
            for ch in code:
                o = ord(ch)
                if o < 128 or 0x400 <= o <= 0x4FF or ch in TYPO or ch in SAFE:
                    continue
                if ch in ("️", "‍"):
                    continue
                hint = BANNED.get(ch)
                problems.append(f"{os.path.relpath(path, ROOT)}:{n}: {ch!r} U+{o:04X}"
                                + (f" — замени на {hint}" if hint else " — не проверен в Roblox"))
    return problems


if __name__ == "__main__":
    probs = check()
    for p in probs:
        print(p)
    print("символы: " + ("OK" if not probs else f"{len(probs)} проблем"))
    sys.exit(1 if probs else 0)
