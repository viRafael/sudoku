#!/usr/bin/env python3
"""Mata o processo do app no meio de uma partida e confere que ela volta.

    python3 tool/e2e/kill_and_resume.py caminho/do/app-debug.apk

Precisa de um único aparelho ou emulador no adb, com o sistema em inglês. APAGA
OS DADOS do app nesse aparelho. Só olha a tela pelo uiautomator quando o app
está no início: na partida, o cronômetro muda a cada segundo e o uiautomator
não consegue uma tela parada.
"""

import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

PACKAGE = "io.github.virafael.sudoku"
DUMP = "/sdcard/sudoku-window.xml"


def adb(*args: str, check: bool = True) -> str:
    result = subprocess.run(
        ["adb", *args], capture_output=True, text=True, timeout=120
    )
    if check and result.returncode != 0:
        raise SystemExit(f"adb {' '.join(args)}: {result.stdout}{result.stderr}")
    return result.stdout


def launch() -> None:
    adb("shell", "am", "start", "-W", "-n", f"{PACKAGE}/.MainActivity")


def find(label: str, timeout: float = 60) -> tuple[int, int]:
    """Centro do primeiro elemento cujo texto ou descrição contém [label]."""
    deadline = time.monotonic() + timeout
    seen: list[str] = []
    while time.monotonic() < deadline:
        adb("shell", "rm", "-f", DUMP)
        adb("shell", "uiautomator", "dump", DUMP, check=False)
        xml = adb("shell", "cat", DUMP, check=False)
        if xml.lstrip().startswith("<"):
            seen = []
            for node in ET.fromstring(xml).iter("node"):
                text = f"{node.get('text', '')} {node.get('content-desc', '')}"
                seen.append(text.strip())
                if label in text:
                    x1, y1, x2, y2 = map(
                        int, re.findall(r"\d+", node.get("bounds", ""))
                    )
                    return (x1 + x2) // 2, (y1 + y2) // 2
        time.sleep(1)
    raise SystemExit(f"'{label}' não apareceu. Na tela: {[s for s in seen if s]}")


def tap(label: str) -> None:
    x, y = find(label)
    adb("shell", "input", "tap", str(x), str(y))


def pid() -> str:
    return adb("shell", "pidof", PACKAGE, check=False).strip()


def main() -> None:
    adb("install", "-r", sys.argv[1])
    adb("shell", "pm", "clear", PACKAGE)
    launch()
    tap("Easy")
    time.sleep(5)  # gerar e gravar a partida

    first = pid()
    if not first:
        raise SystemExit("o app não está rodando depois de começar a partida")
    adb("shell", "am", "force-stop", PACKAGE)
    if pid():
        raise SystemExit("o processo não morreu")

    launch()
    find("Game in progress")
    find("Continue")
    print(f"ok: processo {first} morto e a partida voltou no {pid()}")


if __name__ == "__main__":
    main()
