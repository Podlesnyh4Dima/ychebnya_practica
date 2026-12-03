-- Run only against the training database created by schema.sql + demo_data.sql.
\set ON_ERROR_STOP on
BEGIN;
CREATE TEMP TABLE test_results (scenario text PRIMARY KEY, passed boolean, actual_state text);

CREATE FUNCTION pg_temp.check_statement(test_id text, statement text, expected_state text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE actual_state text;
BEGIN
    BEGIN
        EXECUTE statement;
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS actual_state = RETURNED_SQLSTATE;
    END;
    INSERT INTO test_results VALUES (test_id, actual_state IS NOT DISTINCT FROM expected_state,
                                    coalesce(actual_state, 'SUCCESS'));
END;
$$;

SELECT pg_temp.check_statement('S01_duplicate_activity',
    'INSERT INTO studio.player_activity SELECT * FROM studio.player_activity LIMIT 1', '23505');
SELECT pg_temp.check_statement('S02_unknown_player',
    $$INSERT INTO studio.player_activity VALUES (-1, '2026-12-01')$$, '23503');
SELECT pg_temp.check_statement('S03_zero_hours',
    'UPDATE studio.task SET cost_hours=0 WHERE task_id=(SELECT min(task_id) FROM studio.task)', '23514');
SELECT pg_temp.check_statement('S04_negative_amount',
    'UPDATE studio.purchase SET amount=-1', '23514');
SELECT pg_temp.check_statement('S05_invalid_retention',
    'UPDATE studio.metric_snapshot SET d1=1.1', '23514');
SELECT pg_temp.check_statement('S06_self_dependency',
    'INSERT INTO studio.task_dependency SELECT project_id, task_id, task_id FROM studio.task LIMIT 1', '23514');

INSERT INTO studio.game_project (title, genre, monetization_model, producer_id, current_stage_id, start_date)
SELECT 'Second test project', genre, monetization_model, producer_id, current_stage_id, start_date
FROM studio.game_project ORDER BY project_id LIMIT 1;
INSERT INTO studio.product (project_id, name, price, kind)
SELECT project_id, 'Other project product', 1, 'ITEM'
FROM studio.game_project WHERE title='Second test project';
INSERT INTO studio.sprint (project_id, number, start_date, end_date, capacity_hours)
SELECT project_id, 1, '2026-12-01', '2026-12-07', 40
FROM studio.game_project WHERE title='Second test project';

SELECT pg_temp.check_statement('S07_cross_project_purchase',
    $$INSERT INTO studio.purchase (project_id, player_id, product_id, purchase_date, amount)
      SELECT p.project_id, p.player_id, x.product_id, current_timestamp, 1
      FROM studio.player p CROSS JOIN studio.product x
      WHERE x.name='Other project product' LIMIT 1$$, '23503');
SELECT pg_temp.check_statement('S08_cross_project_sprint',
    $$UPDATE studio.task SET sprint_id=(SELECT s.sprint_id FROM studio.sprint s
      JOIN studio.game_project p USING(project_id) WHERE p.title='Second test project')$$, '23503');
SELECT pg_temp.check_statement('S09_ratio_with_zero_cpi',
    'UPDATE studio.metric_snapshot SET cpi=0, ltv=100, roi=2', '23514');
SELECT pg_temp.check_statement('S10_ratio_with_unknown_cpi',
    'UPDATE studio.metric_snapshot SET cpi=NULL, ltv=100, roi=2', '23514');
SELECT pg_temp.check_statement('S11_nonfinite_amount',
    $$UPDATE studio.purchase SET amount='NaN'::numeric$$, '23514');
SELECT pg_temp.check_statement('S12_zero_cpi_without_ratio',
    'UPDATE studio.metric_snapshot SET cpi=0, roi=NULL', NULL);
SELECT pg_temp.check_statement('S13_task_without_sprint',
    'UPDATE studio.task SET sprint_id=NULL', NULL);
SELECT pg_temp.check_statement('S14_duplicate_leaderboard',
    'INSERT INTO studio.leaderboard_entry SELECT * FROM studio.leaderboard_entry LIMIT 1', '23505');

SELECT scenario, CASE WHEN passed THEN 'PASS' ELSE 'FAIL' END AS result, actual_state
FROM test_results ORDER BY scenario;
SELECT count(*) FILTER (WHERE passed) AS passed, count(*) FILTER (WHERE NOT passed) AS failed
FROM test_results;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM test_results WHERE NOT passed) THEN
        RAISE EXCEPTION 'Database regression scenarios failed';
    END IF;
END;
$$;
ROLLBACK;
