#!/usr/bin/env python3
"""Atualiza o app por cima de uma versão antiga e confere que nada se perdeu.

    python3 tool/e2e/upgrade.py antigo.apk novo.apk FORMATO

FORMATO é o schemaVersion da partida salva pela versão antiga: 1 na v1.0.1 e 2
na v1.1.0.

Os dois APKs precisam da mesma chave, e o novo, de um versionCode maior. Na
versão antiga: muda configurações e começa uma partida de Especialista. Depois
de atualizar: confere que o arquivo da partida não mudou, a partida casa por
casa e as configurações, e resolve a partida até o fim só com dicas, que conta
nas estatísticas sem entrar nos tempos. No começo, repete a parte da partida salva com
o Fácil, que é rápido.

Precisa de um único emulador no adb, em inglês e com `adb root`, para ler os
arquivos do app. APAGA OS DADOS do app nesse emulador.
"""

import json
import re
import sys
import time
import xml.etree.ElementTree as ET

from kill_and_resume import DUMP, PACKAGE, adb, find, launch, pid, tap

DATA = f"/data/data/{PACKAGE}"
SAVED = f"{DATA}/app_flutter/saved_game.json"
STATS = f"{DATA}/app_flutter/stats.json"
PREFS = f"{DATA}/shared_prefs/FlutterSharedPreferences.xml"


def check(condition: bool, message: str) -> None:
    if not condition:
        raise SystemExit(f"FALHOU: {message}")
    print(f"  ok: {message}")


def nodes() -> list[ET.Element]:
    """Os elementos da tela. O cronômetro precisa estar oculto."""
    for _ in range(10):
        adb("shell", "rm", "-f", DUMP)
        adb("shell", "uiautomator", "dump", DUMP, check=False)
        xml = adb("shell", "cat", DUMP, check=False)
        if xml.lstrip().startswith("<"):
            return list(ET.fromstring(xml).iter("node"))
        time.sleep(0.5)
    raise SystemExit("o uiautomator não conseguiu ler a tela")


def label(node: ET.Element) -> str:
    return f"{node.get('text', '')} {node.get('content-desc', '')}".strip()


def tap_scrolling(text: str) -> None:
    """Toca num item de uma lista, rolando até ele aparecer: a lista só monta
    o que está perto da tela, e cada versão tem uma altura."""
    width, height = map(
        int, re.findall(r"(\d+)x(\d+)", adb("shell", "wm", "size"))[-1]
    )
    for _ in range(8):
        if any(text in label(n) for n in nodes()):
            tap(text)
            return
        x = str(width // 2)
        up, down = str(height * 3 // 10), str(height * 6 // 10)
        # Devagar, para parar onde o dedo parou, sem deslizar mais.
        adb("shell", "input", "swipe", x, down, x, up, "800")
        time.sleep(1)
    raise SystemExit(f"'{text}' não apareceu nem rolando a tela")


def package_info() -> tuple[int, str]:
    dump = adb("shell", "dumpsys", "package", PACKAGE)
    code = int(re.search(r"versionCode=(\d+)", dump)[1])
    return code, re.search(r"firstInstallTime=(.+)", dump)[1].strip()


def saved_game() -> dict:
    return json.loads(adb("shell", "cat", SAVED))


def saved_hash() -> str:
    return adb("shell", "sha256sum", SAVED).split()[0]


def preferences() -> dict[str, str]:
    root = ET.fromstring(adb("shell", "cat", PREFS))
    return {e.get("name"): e.get("value") or e.text or "" for e in root}


def board_on_screen() -> dict[int, str]:
    """Texto lido em cada casa: índice → '4, fixed', 'empty', 'notes 1, 2'…"""
    cells = {}
    for node in nodes():
        match = re.match(r"Row (\d), column (\d): (.*)", label(node), re.S)
        if match:
            row, column, content = match.groups()
            cells[(int(row) - 1) * 9 + int(column) - 1] = content
    return cells


def check_board(game: dict, cells: dict[int, str]) -> None:
    check(len(cells) == 81, "as 81 casas estão na tela")
    board = game["board"]
    for i, content in cells.items():
        value = board["v"][i]
        given = board["g"][i] == "1"
        mask = board["n"].get(str(i), 0)
        if value == ".":
            notes = [str(n) for n in range(1, 10) if mask >> (n - 1) & 1]
            same = re.findall(r"\d", content) == notes
        else:
            same = content.startswith(value) and ("fixed" in content) == given
        if not same:
            raise SystemExit(f"FALHOU: casa {i}: tela '{content}', arquivo '{value}'")
    print("  ok: pistas, números e anotações iguais aos do arquivo antigo")


def play_old(level: str, schema: int) -> dict:
    """Começa uma partida na versão antiga, com um número e duas anotações."""
    tap(level)
    find("Row 1, column 1", timeout=90)
    time.sleep(2)
    game = saved_game()
    empty = [i for i, v in enumerate(game["board"]["v"]) if v == "."]

    def cell(i: int) -> None:
        tap(f"Row {i // 9 + 1}, column {i % 9 + 1}")

    cell(empty[0])
    tap(f"Number {game['solution'][empty[0]]}")
    tap("Pencil")
    cell(empty[1])
    tap("Note 1")
    tap("Note 9")
    time.sleep(2)  # o salvamento espera 400 ms
    game = saved_game()
    check(game["schemaVersion"] == schema, f"{level}: salva no formato {schema}")
    check(len(game["undo"]) == 3, "três jogadas no histórico")
    check(game["board"]["n"].get(str(empty[1])) == 0b100000001, "anotações 1 e 9")
    return game


def upgrade(old: str, new: str, level: str, schema: int) -> dict:
    print(f"{level}: versão antiga")
    adb("uninstall", PACKAGE, check=False)
    adb("install", old)
    launch()
    tap("Settings")
    tap("Dark")
    tap_scrolling("Show timer")
    tap_scrolling("Hide completed numbers")
    adb("shell", "input", "keyevent", "BACK")
    before = play_old(level, schema)
    settings = preferences()
    code, installed = package_info()
    adb("shell", "am", "force-stop", PACKAGE)
    saved = saved_hash()

    print(f"{level}: atualização")
    adb("install", "-r", new)
    new_code, new_installed = package_info()
    check(new_code > code, f"versionCode {code} → {new_code}")
    check(new_installed == installed, "atualizou por cima, sem reinstalar")
    launch()
    find("Game in progress")
    find(level)
    check(saved_hash() == saved, "arquivo da partida igual, byte a byte")
    tap("Settings")
    dark = [n for n in nodes() if label(n) == "Dark"]
    check(bool(dark) and dark[0].get("checked") == "true", "tema escuro mantido")
    adb("shell", "input", "keyevent", "BACK")
    tap("Continue")
    find("Row 1, column 1")
    cells = board_on_screen()
    check_board(before, cells)
    timer = [t for t in map(label, nodes()) if re.search(r"\d:\d\d", t)]
    check(not timer, "cronômetro continua oculto")
    now = preferences()
    check(
        bool(settings) and all(now.get(k) == v for k, v in settings.items()),
        f"{len(settings)} configurações com o mesmo valor",
    )

    tap("Undo")
    time.sleep(2)
    after = saved_game()
    check(after["schemaVersion"] == 2, "partida gravada no formato atual")
    check(len(after["undo"]) == 2 and len(after["redo"]) == 1, "desfazer funciona")
    for key in ("solution", "difficulty", "mistakes"):
        check(after[key] == before[key], f"'{key}' igual")
    check(after["elapsedMs"] >= before["elapsedMs"], "tempo de jogo mantido")
    return after


def solve_with_hints(game: dict) -> None:
    """Pede dicas até acabar: todas precisam funcionar na partida antiga."""
    print("dicas até o fim")
    missing = game["board"]["v"].count(".")
    hint = find("Hint")
    show = None
    seen: dict[str, int] = {}
    for count in range(1, missing + 1):
        adb("shell", "input", "tap", *map(str, hint))
        time.sleep(0.4)
        texts = [label(n) for n in nodes()]
        panel = next((t for t in texts if "Look at" in t), None)
        if panel is None:
            raise SystemExit(f"FALHOU: dica {count} não abriu. Na tela: {texts}")
        name = re.split(r"[.\n]", panel)[0]
        seen[name] = seen.get(name, 0) + 1
        show = show or find("Show the number")
        adb("shell", "input", "tap", *map(str, show))
        time.sleep(0.4)
    find("Puzzle solved")
    print(f"  ok: {missing} dicas resolveram a partida: {seen}")


def check_stats() -> None:
    time.sleep(2)
    levels = json.loads(adb("shell", "cat", STATS))["levels"]
    check(
        levels == {"expert": {"done": 1, "timed": 0, "sumMs": 0}},
        "estatísticas: uma concluída, sem tempo, porque teve dica",
    )
    check(not adb("shell", "ls", SAVED, check=False).strip(), "partida apagada")


def main() -> None:
    old, new = sys.argv[1:3]
    schema = int(sys.argv[3])
    adb("root")
    adb("wait-for-device")
    upgrade(old, new, "Easy", schema)
    solve_with_hints(upgrade(old, new, "Expert", schema))
    check_stats()
    check(bool(pid()), "o app continua aberto")


if __name__ == "__main__":
    main()
