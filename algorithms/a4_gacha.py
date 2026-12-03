import bisect
import itertools
import math
import random

def prepare(items):
    if not items or any(not math.isfinite(weight) or weight <= 0 for _, weight in items):
        raise ValueError("Вес каждой награды должен быть положительным")
    ids = [item for item, _ in items]
    sums = list(itertools.accumulate(weight for _, weight in items))
    if not math.isfinite(sums[-1]):
        raise ValueError("Суммарный вес должен быть конечным")
    return ids, sums

def choose(table, rng):
    ids, sums = table
    sample = rng.random()
    if not math.isfinite(sample) or not 0 <= sample < 1:
        raise ValueError("Случайное значение должно принадлежать [0, 1)")
    value = sample * sums[-1]
    return ids[min(bisect.bisect_right(sums, value), len(ids) - 1)]

def roll(rare, common, counter, rng, base=0.02,
         start=60, step=0.06, guarantee=90):
    if not isinstance(counter, int) or counter < 0:
        raise ValueError("Счётчик должен быть неотрицательным целым числом")
    if not isinstance(start, int) or not isinstance(guarantee, int) or not 0 <= start < guarantee:
        raise ValueError("Порог гарантии должен превышать начало её роста")
    if not math.isfinite(base) or not 0 <= base <= 1 or not math.isfinite(step) or step < 0:
        raise ValueError("Недопустимые параметры вероятности")
    if counter + 1 >= guarantee:
        chance = 1
    elif counter >= start:
        chance = min(1, base + (counter - start + 1) * step)
    else:
        chance = base

    sample = rng.random()
    if not math.isfinite(sample) or not 0 <= sample < 1:
        raise ValueError("Случайное значение должно принадлежать [0, 1)")
    if sample < chance:
        return choose(rare, rng), True, 0
    return choose(common, rng), False, counter + 1

def main():
    rare = prepare([("Легенда A", 1), ("Легенда B", 3)])
    common = prepare([("Обычная 1", 50), ("Обычная 2", 30),
                      ("Обычная 3", 20)])
    rng = random.Random(2026)
    counter = 0

    for number in range(1, 11):
        item, is_rare, counter = roll(rare, common, counter, rng)
        print(number, item, "редкая:", is_rare, "счётчик:", counter)

    rng = random.Random(2026)
    counter = rare_count = longest_gap = 0
    attempts = 1_000_000

    for _ in range(attempts):
        _, is_rare, counter = roll(rare, common, counter, rng)
        rare_count += is_rare
        longest_gap = max(longest_gap, counter)

    print("Доля редких наград:", round(rare_count / attempts, 4))
    print("Максимальная серия без редкой награды:", longest_gap)

if __name__ == "__main__":
    main()
