#!/usr/bin/env python3
"""Compara o tempo de abertura de duas versões do app no mesmo emulador.

    python3 tool/e2e/startup.py antigo.apk novo.apk

Dez aberturas a frio de cada versão, com uma partida salva, em blocos
alternados de cinco: se o emulador ficar mais lento ou mais rápido no caminho,
isso pesa nas duas. O tempo é o TotalTime do `am start -W`, até o primeiro
quadro. A primeira abertura depois de instalar não conta.

Só mede e mostra: um emulador do CI varia demais para reprovar por tempo.
APAGA OS DADOS do app nesse emulador.
"""

import os
import re
import statistics
import sys
import time

from kill_and_resume import PACKAGE, adb, find, launch, tap

BLOCKS = 2
PER_BLOCK = 5


def cold_start() -> int:
    adb("shell", "am", "force-stop", PACKAGE)
    time.sleep(2)
    out = adb("shell", "am", "start", "-W", "-n", f"{PACKAGE}/.MainActivity")
    if "LaunchState: COLD" not in out:
        raise SystemExit(f"a abertura não foi a frio: {out}")
    total = int(re.search(r"TotalTime: (\d+)", out)[1])
    time.sleep(2)
    return total


def block(apk: str) -> list[int]:
    adb("uninstall", PACKAGE, check=False)
    adb("install", apk)
    launch()
    tap("Easy")
    time.sleep(5)  # gerar e gravar a partida
    adb("shell", "am", "force-stop", PACKAGE)
    launch()
    find("Game in progress")
    return [cold_start() for _ in range(PER_BLOCK)]


def main() -> None:
    old, new = sys.argv[1:3]
    times: dict[str, list[int]] = {"antiga": [], "nova": []}
    for _ in range(BLOCKS):
        times["antiga"] += block(old)
        times["nova"] += block(new)
    lines = [
        f"abertura {name}: mediana {statistics.median(ms):.0f} ms, "
        f"menor {min(ms)}, maior {max(ms)}, todas {ms}"
        for name, ms in times.items()
    ]
    print("\n".join(lines))
    if summary := os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(summary, "a") as f:
            f.write("\n\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
