#!/usr/bin/env python3
"""Confere que o calendário do desafio diário começa no mês do lançamento.

    gh release list --json tagName --jq '.[].tagName' \
      | python3 tool/release/check_first_day.py v1.2.0

O lançamento é o da primeira versão publicada com o desafio. A entrada traz as
versões já publicadas, uma por linha:

- nenhuma tem o desafio: esta é a do lançamento, e o primeiro dia tem que ser
  do mês de hoje, no horário de Brasília;
- alguma tem: o primeiro dia não pode mudar, porque mudaria os dias que já
  estão no calendário de quem joga.

Precisa das tags no clone. Só usa a biblioteca padrão do Python.
"""

import re
import subprocess
import sys
from datetime import datetime, timedelta, timezone

SOURCE = "lib/domain/entities/daily_puzzle.dart"
BRASILIA = timezone(timedelta(hours=-3))

Date = tuple[int, int, int]


def first_day(source: str) -> Date:
    found = re.findall(
        r"static const first = DailyDate\._\((\d+), (\d+), (\d+)\);", source
    )
    if len(found) != 1:
        raise SystemExit(f"::error::Não achei DailyDate.first em {SOURCE}")
    year, month, day = map(int, found[0])
    return year, month, day


def problem(first: Date, today: tuple[int, int], released: list[Date]) -> str | None:
    """O que está errado, ou None. [released]: o primeiro dia de cada versão
    publicada que já tem o desafio."""
    text = "%04d-%02d-%02d" % first
    if first[2] != 1:
        return f"O calendário começa em {text}, não no dia 1º"
    if released:
        if any(other != first for other in released):
            return f"O primeiro dia mudou para {text} depois do lançamento"
        return None
    if first[:2] != today:
        return (
            f"O calendário começa em {text}, mas o lançamento é em "
            "%04d-%02d. Mude DailyDate.first" % today
        )
    return None


def source_at(tag: str) -> str | None:
    """O arquivo na versão [tag], ou None se ela ainda não tinha o desafio."""
    ref = f"refs/tags/{tag}"
    # Sem a tag no clone não dá para saber: melhor falhar que supor.
    subprocess.run(
        ["git", "rev-parse", "--verify", "--quiet", ref],
        check=True,
        capture_output=True,
    )
    result = subprocess.run(
        ["git", "show", f"{ref}:{SOURCE}"], capture_output=True, text=True
    )
    return result.stdout if result.returncode == 0 else None


def main() -> int:
    current = sys.argv[1]
    published = [t for t in sys.stdin.read().split() if t != current]
    sources = [source_at(t) for t in published]
    now = datetime.now(BRASILIA)
    with open(SOURCE, encoding="utf-8") as file:
        found = problem(
            first_day(file.read()),
            (now.year, now.month),
            [first_day(s) for s in sources if s is not None],
        )
    print(f"::error::{found}" if found else "ok: primeiro dia do calendário")
    return int(found is not None)


if __name__ == "__main__":
    sys.exit(main())
