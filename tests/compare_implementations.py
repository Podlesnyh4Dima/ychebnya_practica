"""Compare common fixtures across independently executed Python and Java code."""
from pathlib import Path
import math
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'algorithms'))
import a1_beta_metrics as beta
import a2_cpm as cpm
import a3_sprint_knapsack as sprint
import a4_gacha as rewards
import a5_leaderboard as leaderboard

lines = Path(__file__).with_name('java_after.txt').read_text(encoding='utf-8').splitlines()
output = {line.split()[0]: line.split()[1:] for line in lines if line.startswith(
    ('METRICS ', 'CPM ', 'SPRINT ', 'REWARD ', 'TOP '))}
metrics = beta.calculate_metrics([(1, 0), (2, 0)],
    [(1, 0), (2, 0), (1, 1), (2, 1), (1, 7)], [(1, 1, 100)], 20, 7)
expected = [metrics[key] for key in ('d1', 'd7', 'ltv', 'roi')]
assert len(output['METRICS']) == len(expected)
assert all(math.isclose(float(a), b, rel_tol=1e-10, abs_tol=1e-10)
           for a, b in zip(output['METRICS'], expected))
print('C01_metrics PASS')
schedule = cpm.critical_path({'A': (2, []), 'B': (3, ['A']), 'C': (1, ['A'])})
assert output['CPM'] == [str(schedule[7]), str(schedule[5]['C']), ','.join(schedule[6])]
print('C02_critical_path PASS')
value, tasks, hours = sprint.knapsack([('A', 2, 3), ('B', 3, 4)], 3)
assert output['SPRINT'] == [str(value), str(hours), ','.join(tasks)]
print('C03_sprint PASS')

class FixedRandom:
    def __init__(self):
        self.samples = iter((.99, .25))

    def random(self):
        return next(self.samples)

item, rare, counter = rewards.roll(rewards.prepare([('R', 1)]),
    rewards.prepare([('C', 1)]), 89, FixedRandom())
assert output['REWARD'] == [item, str(rare).lower(), str(counter)]
print('C04_reward PASS')
top = leaderboard.top_k([(3, 10), (1, 10), (2, 10)], 2)
assert output['TOP'] == [','.join(f'{player}:{score}' for player, score in top)]
print('C05_leaderboard PASS')
