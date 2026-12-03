"""Regression scenarios for the procedural implementations."""
import itertools
import math
from pathlib import Path
import random
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'algorithms'))
import a1_beta_metrics as beta
import a2_cpm as cpm
import a3_sprint_knapsack as sprint
import a4_gacha as rewards
import a5_leaderboard as leaderboard


class AlgorithmTests(unittest.TestCase):
    def test_P01_metrics_known_cohort(self):
        result = beta.calculate_metrics(
            [(1, 0), (2, 0)], [(1, 0), (2, 0), (1, 1), (2, 1), (1, 7)],
            [(1, 1, 100)], 20, 7)
        expected = {'d1': 1, 'd7': .5, 'arpu': 50, 'arppu': 100,
                    'arpdau': 20, 'cpi': 10, 'conversion': .5}
        for key, value in expected.items():
            self.assertAlmostEqual(result[key], value)

    def test_P02_retention_mature_users_and_duplicate_sessions(self):
        self.assertEqual(beta.retention(
            [(1, 0), (2, 6)], [(1, 7), (1, 7), (2, 7)], 7, 7), 1)

    def test_P03_empty_cohort(self):
        with self.assertRaises(ValueError):
            beta.calculate_metrics([], [], [], 0, 7)

    def test_P04_negative_spend(self):
        with self.assertRaises(ValueError):
            beta.calculate_metrics([(1, 0)], [], [], -1, 7)

    def test_P05_observation_window(self):
        result = beta.calculate_metrics([(1, 2)], [(1, 0), (1, 2), (1, 9)],
                                        [(1, 1, 10), (1, 2, 100), (1, 9, 20)], 10, 7)
        self.assertEqual(result['arpu'], 100)
        self.assertEqual(result['arpdau'], 100)

    def test_P06_zero_spend_ratio_is_undefined(self):
        result = beta.calculate_metrics([(1, 0)], [(1, 0)], [], 0, 7)
        self.assertIsNone(result['roi'])

    def test_P07_duplicate_install(self):
        with self.assertRaises(ValueError):
            beta.calculate_metrics([(1, 0), (1, 1)], [], [], 10, 7)

    def test_P08_invalid_purchase(self):
        for amount in (-1, float('nan'), float('inf')):
            with self.subTest(amount=amount), self.assertRaises(ValueError):
                beta.calculate_metrics([(1, 0)], [], [(1, 0, amount)], 10, 7)

    def test_P09_critical_path_and_slack(self):
        result = cpm.critical_path({'A': (2, []), 'B': (3, ['A']), 'C': (1, ['A'])})
        self.assertEqual(result[6], ['A', 'B'])
        self.assertEqual(result[7], 5)
        self.assertEqual(result[5], {'A': 0, 'B': 0, 'C': 2})

    def test_P10_cycle(self):
        with self.assertRaises(ValueError):
            cpm.critical_path({'A': (1, ['B']), 'B': (1, ['A'])})

    def test_P11_unknown_predecessor_and_zero_duration(self):
        for graph in ({'A': (1, ['X'])}, {'A': (0, [])}):
            with self.subTest(graph=graph), self.assertRaises(ValueError):
                cpm.critical_path(graph)

    def test_P12_empty_graph(self):
        self.assertEqual(cpm.critical_path({})[6:], ([], 0))

    def test_P13_knapsack_against_exhaustive_search(self):
        rng = random.Random(37)
        for case in range(120):
            items = [(str(i), rng.randint(1, 9), rng.randint(0, 25))
                     for i in range(rng.randint(0, 8))]
            capacity = rng.randint(0, 20)
            optimum = 0
            for mask in itertools.product((False, True), repeat=len(items)):
                hours = sum(x[1] for x, take in zip(items, mask) if take)
                if hours <= capacity:
                    optimum = max(optimum, sum(x[2] for x, take in zip(items, mask) if take))
            value, selected, used = sprint.knapsack(items, capacity)
            with self.subTest(case=case):
                self.assertEqual(value, optimum)
                chosen = [x for x in items if x[0] in selected]
                self.assertEqual(len(selected), len(set(selected)))
                self.assertEqual(used, sum(x[1] for x in chosen))
                self.assertEqual(value, sum(x[2] for x in chosen))
                self.assertLessEqual(used, capacity)

    def test_P14_negative_capacity(self):
        with self.assertRaises(ValueError):
            sprint.knapsack([], -1)

    def test_P15_greedy_zero_cost(self):
        with self.assertRaises(ValueError):
            sprint.greedy([('A', 0, 10)], 10)

    def test_P16_guarantee_and_counter(self):
        rare = rewards.prepare([('R', 1)])
        common = rewards.prepare([('C', 1)])
        self.assertEqual(rewards.roll(rare, common, 89, random.Random(1)), ('R', True, 0))
        self.assertEqual(rewards.roll(rare, common, 0, random.Random(1), base=0),
                         ('C', False, 1))

    def test_P17_invalid_reward_weights(self):
        for items in ([], [('R', 0)], [('R', -1)], [('R', math.nan)], [('R', math.inf)]):
            with self.subTest(items=items), self.assertRaises(ValueError):
                rewards.prepare(items)

    def test_P18_invalid_drop_parameters(self):
        table = rewards.prepare([('R', 1)])
        for kwargs in ({'counter': -1}, {'counter': 0, 'base': 1.1},
                       {'counter': 0, 'guarantee': 0}, {'counter': 0, 'step': -1}):
            with self.subTest(kwargs=kwargs), self.assertRaises(ValueError):
                rewards.roll(table, table, rng=random.Random(1), **kwargs)

    def test_P19_weight_boundary(self):
        class FixedRandom:
            def random(self):
                return .25
        self.assertEqual(rewards.choose(rewards.prepare([('A', 1), ('B', 3)]), FixedRandom()), 'B')

    def test_P20_leaderboard_against_sort(self):
        rng = random.Random(42)
        for case in range(120):
            scores = [(i, rng.randint(0, 10)) for i in range(rng.randint(0, 80))]
            k = rng.randint(0, 90)
            expected = sorted(scores, key=lambda x: (-x[1], x[0]))[:k]
            with self.subTest(case=case):
                self.assertEqual(leaderboard.top_k(scores, k), expected)

    def test_P21_leaderboard_ties(self):
        self.assertEqual(leaderboard.top_k([(3, 10), (1, 10), (2, 10)], 2), [(1, 10), (2, 10)])

    def test_P22_leaderboard_empty_and_nonpositive_k(self):
        self.assertEqual(leaderboard.top_k([], 5), [])
        self.assertEqual(leaderboard.top_k([(1, 10)], 0), [])
        self.assertEqual(leaderboard.top_k([(1, 10)], -1), [])


if __name__ == '__main__':
    unittest.main(verbosity=2)
