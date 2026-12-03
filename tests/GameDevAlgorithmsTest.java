import java.util.*;

public final class GameDevAlgorithmsTest {
    private static int failed;
    private static int passed;

    private static void check(boolean condition) {
        if (!condition) throw new AssertionError("Unexpected result");
    }

    private static void rejects(Runnable action) {
        try {
            action.run();
        } catch (IllegalArgumentException ex) {
            return;
        }
        throw new AssertionError("Expected IllegalArgumentException");
    }

    private static void scenario(String id, Runnable action) {
        try {
            action.run();
            passed++;
            System.out.println(id + " PASS");
        } catch (Exception | AssertionError ex) {
            failed++;
            System.out.println(id + " FAIL " + ex);
        }
    }

    private static GameDevAlgorithms.BetaInput beta(double spend) {
        return new GameDevAlgorithms.BetaInput(
            List.of(new GameDevAlgorithms.Install(1, 0), new GameDevAlgorithms.Install(2, 0)),
            List.of(new GameDevAlgorithms.Session(1, 0), new GameDevAlgorithms.Session(2, 0),
                    new GameDevAlgorithms.Session(1, 1), new GameDevAlgorithms.Session(2, 1),
                    new GameDevAlgorithms.Session(1, 7)),
            List.of(new GameDevAlgorithms.Purchase(1, 1, 100)), spend, 7, .35, .12, 1);
    }

    public static void main(String[] args) {
        var metrics = new GameDevAlgorithms.BetaMetricsAlgorithm();
        var cpm = new GameDevAlgorithms.CriticalPathAlgorithm();
        var top = new GameDevAlgorithms.TopKAlgorithm();
        var rare = GameDevAlgorithms.prepareRewards(List.of(new GameDevAlgorithms.WeightedReward("R", 1, true)));
        var common = GameDevAlgorithms.prepareRewards(List.of(new GameDevAlgorithms.WeightedReward("C", 1, false)));
        var drop = new GameDevAlgorithms.GuaranteedDropAlgorithm();

        scenario("J01_metrics", () -> {
            var result = metrics.execute(beta(20));
            check(result.d1() == 1 && result.d7() == .5 && result.arpu() == 50);
            check(result.arppu() == 100 && result.arpdau() == 20 && result.cpi() == 10 && result.go());
        });
        scenario("J02_negative_spend", () -> rejects(() -> metrics.execute(beta(-1))));
        scenario("J03_zero_spend", () -> {
            var result = metrics.execute(beta(0));
            check(Objects.isNull(result.roi()) && !result.go());
        });
        scenario("J04_empty_cohort", () -> rejects(() -> metrics.execute(
            new GameDevAlgorithms.BetaInput(List.of(), List.of(), List.of(), 0, 7, .35, .12, 1))));
        scenario("J05_window", () -> {
            var result = metrics.execute(new GameDevAlgorithms.BetaInput(
                List.of(new GameDevAlgorithms.Install(1, 2)),
                List.of(new GameDevAlgorithms.Session(1, 0), new GameDevAlgorithms.Session(1, 2),
                        new GameDevAlgorithms.Session(1, 9)),
                List.of(new GameDevAlgorithms.Purchase(1, 1, 10), new GameDevAlgorithms.Purchase(1, 2, 100),
                        new GameDevAlgorithms.Purchase(1, 9, 20)), 10, 7, .35, .12, 1));
            check(result.arpu() == 100 && result.arpdau() == 100);
        });
        scenario("J06_duplicate_install", () -> rejects(() -> metrics.execute(
            new GameDevAlgorithms.BetaInput(List.of(new GameDevAlgorithms.Install(1, 0),
                new GameDevAlgorithms.Install(1, 1)), List.of(), List.of(), 10, 7, .35, .12, 1))));
        scenario("J07_invalid_amount", () -> rejects(() -> metrics.execute(
            new GameDevAlgorithms.BetaInput(List.of(new GameDevAlgorithms.Install(1, 0)), List.of(),
                List.of(new GameDevAlgorithms.Purchase(1, 0, Double.NaN)), 10, 7, .35, .12, 1))));
        scenario("J08_cpm", () -> {
            var result = cpm.execute(Map.of("A", new GameDevAlgorithms.ProjectTask(2, List.of()),
                "B", new GameDevAlgorithms.ProjectTask(3, List.of("A")),
                "C", new GameDevAlgorithms.ProjectTask(1, List.of("A"))));
            check(result.duration() == 5 && result.criticalPath().equals(List.of("A", "B")));
            check(result.slack().get("C") == 2);
        });
        scenario("J09_cycle", () -> rejects(() -> cpm.execute(Map.of(
            "A", new GameDevAlgorithms.ProjectTask(1, List.of("B")),
            "B", new GameDevAlgorithms.ProjectTask(1, List.of("A"))))));
        scenario("J10_unknown_predecessor", () -> rejects(() -> cpm.execute(Map.of(
            "A", new GameDevAlgorithms.ProjectTask(1, List.of("X"))))));
        scenario("J11_empty_graph", () -> check(cpm.execute(Map.of()).duration() == 0));
        scenario("J12_knapsack_exhaustive", () -> {
            var rng = new Random(37);
            for (int c = 0; c < 120; c++) {
                int n = rng.nextInt(9), capacity = rng.nextInt(21), optimum = 0;
                List<GameDevAlgorithms.BacklogItem> items = new ArrayList<>();
                for (int i = 0; i < n; i++) items.add(new GameDevAlgorithms.BacklogItem(
                    "T" + i, 1 + rng.nextInt(9), rng.nextInt(26)));
                for (int mask = 0; mask < (1 << n); mask++) {
                    int hours = 0, value = 0;
                    for (int i = 0; i < n; i++) if ((mask & (1 << i)) != 0) {
                        hours += items.get(i).hours(); value += items.get(i).value();
                    }
                    if (hours <= capacity) optimum = Math.max(optimum, value);
                }
                var result = new GameDevAlgorithms.SprintSelectionAlgorithm(capacity).execute(items);
                int actualValue = 0, actualHours = 0;
                for (var item : items) if (result.tasks().contains(item.name())) {
                    actualValue += item.value(); actualHours += item.hours();
                }
                check(result.value() == optimum && actualValue == optimum);
                check(actualHours == result.usedHours() && actualHours <= capacity);
            }
        });
        scenario("J13_negative_capacity", () -> rejects(() -> new GameDevAlgorithms.SprintSelectionAlgorithm(-1)));
        scenario("J14_guarantee", () -> {
            var result = drop.execute(new GameDevAlgorithms.DropInput(rare, common, 89, 60, 90, .02, .06, .99, .5));
            check(result.rare() && result.nextFailureCount() == 0);
        });
        scenario("J15_invalid_weights", () -> {
            for (double weight : new double[] {0, -1, Double.NaN, Double.POSITIVE_INFINITY}) {
                rejects(() -> GameDevAlgorithms.prepareRewards(List.of(
                    new GameDevAlgorithms.WeightedReward("R", weight, true))));
            }
        });
        scenario("J16_invalid_counter", () -> rejects(() -> drop.execute(
            new GameDevAlgorithms.DropInput(rare, common, -1, 60, 90, .02, .06, .5, .5))));
        scenario("J17_invalid_random", () -> rejects(() -> drop.execute(
            new GameDevAlgorithms.DropInput(rare, common, 0, 60, 90, .02, .06, 1, .5))));
        scenario("J18_reward_boundary", () -> {
            var table = GameDevAlgorithms.prepareRewards(List.of(
                new GameDevAlgorithms.WeightedReward("A", 1, true),
                new GameDevAlgorithms.WeightedReward("B", 3, true)));
            var result = drop.execute(new GameDevAlgorithms.DropInput(table, common, 89, 60, 90, .02, .06, 0, .25));
            check(result.reward().equals("B"));
        });
        scenario("J19_top_sort", () -> {
            var rng = new Random(42);
            for (int c = 0; c < 120; c++) {
                List<GameDevAlgorithms.PlayerScore> scores = new ArrayList<>();
                int size = rng.nextInt(81), k = rng.nextInt(91);
                for (int i = 0; i < size; i++) scores.add(new GameDevAlgorithms.PlayerScore(i, rng.nextInt(11)));
                var expected = scores.stream().sorted(Comparator.comparingInt(GameDevAlgorithms.PlayerScore::score)
                    .reversed().thenComparingInt(GameDevAlgorithms.PlayerScore::playerId)).limit(k).toList();
                check(top.execute(new GameDevAlgorithms.LeaderboardInput(scores, k)).equals(expected));
            }
        });
        scenario("J20_top_tie", () -> check(top.execute(new GameDevAlgorithms.LeaderboardInput(List.of(
            new GameDevAlgorithms.PlayerScore(3, 10), new GameDevAlgorithms.PlayerScore(1, 10),
            new GameDevAlgorithms.PlayerScore(2, 10)), 2)).equals(List.of(
            new GameDevAlgorithms.PlayerScore(1, 10), new GameDevAlgorithms.PlayerScore(2, 10)))));
        scenario("J21_top_empty", () -> check(top.execute(new GameDevAlgorithms.LeaderboardInput(List.of(), 5)).isEmpty()));
        var result = metrics.execute(beta(20));
        System.out.printf(Locale.ROOT, "METRICS %.12f %.12f %.12f %.12f%n", result.d1(), result.d7(), result.ltv(), result.roi());
        var schedule = cpm.execute(Map.of("A", new GameDevAlgorithms.ProjectTask(2, List.of()),
            "B", new GameDevAlgorithms.ProjectTask(3, List.of("A")),
            "C", new GameDevAlgorithms.ProjectTask(1, List.of("A"))));
        System.out.println("CPM " + schedule.duration() + " " + schedule.slack().get("C")
            + " " + String.join(",", schedule.criticalPath()));
        var selection = new GameDevAlgorithms.SprintSelectionAlgorithm(3).execute(List.of(
            new GameDevAlgorithms.BacklogItem("A", 2, 3), new GameDevAlgorithms.BacklogItem("B", 3, 4)));
        System.out.println("SPRINT " + selection.value() + " " + selection.usedHours()
            + " " + String.join(",", selection.tasks()));
        var reward = drop.execute(new GameDevAlgorithms.DropInput(rare, common, 89, 60, 90, .02, .06, .99, .25));
        System.out.println("REWARD " + reward.reward() + " " + reward.rare() + " " + reward.nextFailureCount());
        var ranking = top.execute(new GameDevAlgorithms.LeaderboardInput(List.of(
            new GameDevAlgorithms.PlayerScore(3, 10), new GameDevAlgorithms.PlayerScore(1, 10),
            new GameDevAlgorithms.PlayerScore(2, 10)), 2));
        System.out.println("TOP " + ranking.stream().map(x -> x.playerId() + ":" + x.score())
            .collect(java.util.stream.Collectors.joining(",")));
        System.out.println("TOTAL " + passed + " passed; " + failed + " failed");
        if (failed > 0) System.exit(1);
    }
}
