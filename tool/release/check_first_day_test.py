#!/usr/bin/env python3
"""python3 tool/release/check_first_day_test.py"""

import unittest

from check_first_day import first_day, problem

DEC, JAN = (2026, 12, 1), (2027, 1, 1)


class FirstDay(unittest.TestCase):
    def test_le_o_codigo(self):
        line = "static const first = DailyDate._(2026, 12, 1);"
        self.assertEqual(first_day(line), DEC)
        with self.assertRaises(SystemExit):
            first_day("static const first = outra;")

    def test_lancamento_no_mesmo_mes(self):
        self.assertIsNone(problem(DEC, (2026, 12), []))

    def test_lancamento_em_outro_mes_ou_ano(self):
        for today in [(2027, 1), (2026, 11), (2027, 12)]:
            self.assertIn("lançamento", problem(DEC, today, []))

    def test_so_o_dia_primeiro(self):
        self.assertIn("dia 1º", problem((2026, 12, 2), (2026, 12), []))

    def test_versoes_seguintes_nao_mudam_o_dia(self):
        self.assertIsNone(problem(DEC, (2027, 3), [DEC, DEC]))
        self.assertIn("mudou", problem(JAN, (2027, 1), [DEC]))


if __name__ == "__main__":
    unittest.main()
