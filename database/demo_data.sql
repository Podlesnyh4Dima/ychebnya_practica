-- Synthetic training data. Apply once after schema.sql.
BEGIN;
SET LOCAL search_path TO studio, public;

INSERT INTO stage (name, seq_no, exit_criteria) VALUES
    ('Концепт', 1, 'Концепция одобрена'),
    ('Прототип', 2, 'Основная механика проверена'),
    ('Продакшен', 3, 'Базовые функции реализованы'),
    ('Бета-тестирование', 4, 'Метрики сопоставлены с планом'),
    ('Релиз', 5, 'Игра опубликована'),
    ('Поддержка', 6, 'Обновление выпущено');

DO $$
DECLARE
    producer_role bigint;
    developer_role bigint;
    producer bigint;
    developer bigint;
    beta_stage bigint;
    project bigint;
    sprint bigint;
    first_task bigint;
    second_task bigint;
    third_task bigint;
    beta_build bigint;
    channel bigint;
    beta_publication bigint;
    first_player bigint;
    second_player bigint;
    item bigint;
    event bigint;
BEGIN
    INSERT INTO role (name, department) VALUES ('Продюсер', 'Управление')
        RETURNING role_id INTO producer_role;
    INSERT INTO role (name, department) VALUES ('Программист', 'Разработка')
        RETURNING role_id INTO developer_role;
    INSERT INTO employee (full_name, role_id, hire_date)
        VALUES ('Учебный продюсер', producer_role, '2026-09-01')
        RETURNING employee_id INTO producer;
    INSERT INTO employee (full_name, role_id, hire_date)
        VALUES ('Учебный разработчик', developer_role, '2026-09-01')
        RETURNING employee_id INTO developer;

    SELECT stage_id INTO beta_stage FROM stage WHERE seq_no = 4;
    INSERT INTO game_project
        (title, genre, monetization_model, producer_id, current_stage_id, start_date)
        VALUES ('Учебная мобильная игра', 'Puzzle', 'F2P_HYBRID', producer, beta_stage, '2026-09-01')
        RETURNING project_id INTO project;
    INSERT INTO stage_gate_decision (project_id, stage_id, decided_by, result, comment)
        VALUES (project, beta_stage, producer, 'RETURN', 'Учебный пример решения');
    INSERT INTO sprint (project_id, number, start_date, end_date, capacity_hours)
        VALUES (project, 1, '2026-11-24', '2026-12-07', 80)
        RETURNING sprint_id INTO sprint;

    INSERT INTO task
        (project_id, stage_id, sprint_id, assignee_id, title, duration_days, cost_hours, priority_value)
        VALUES (project, beta_stage, sprint, developer, 'Сбор событий аналитики', 2, 12, 50)
        RETURNING task_id INTO first_task;
    INSERT INTO task
        (project_id, stage_id, sprint_id, assignee_id, title, duration_days, cost_hours, priority_value)
        VALUES (project, beta_stage, sprint, developer, 'Таблица лидеров', 3, 18, 70)
        RETURNING task_id INTO second_task;
    INSERT INTO task
        (project_id, stage_id, assignee_id, title, duration_days, cost_hours, priority_value)
        VALUES (project, beta_stage, developer, 'Экран результатов', 2, 10, 40)
        RETURNING task_id INTO third_task;
    INSERT INTO task_dependency (project_id, task_id, predecessor_id)
        VALUES (project, second_task, first_task), (project, third_task, second_task);

    INSERT INTO build (project_id, version, build_type, platform, commit_hash)
        VALUES (project, '0.1.0-demo', 'BETA', 'ANDROID', '0000000')
        RETURNING build_id INTO beta_build;
    INSERT INTO defect (project_id, build_id, reporter_id, task_id, severity)
        VALUES (project, beta_build, developer, second_task, 'LOW');
    INSERT INTO store_channel (name, commission_rate)
        VALUES ('Учебный канал', 0)
        RETURNING channel_id INTO channel;
    INSERT INTO publication (project_id, build_id, channel_id, region, kind)
        VALUES (project, beta_build, channel, 'RU', 'BETA')
        RETURNING publication_id INTO beta_publication;

    INSERT INTO player (project_id, channel_id, install_date, country, install_cost)
        VALUES (project, channel, '2026-11-24', 'RU', 45)
        RETURNING player_id INTO first_player;
    INSERT INTO player (project_id, install_date, country, install_cost)
        VALUES (project, '2026-11-24', 'RU', 45)
        RETURNING player_id INTO second_player;
    INSERT INTO player_activity VALUES
        (first_player, '2026-11-24'), (second_player, '2026-11-24'),
        (first_player, '2026-11-25'), (first_player, '2026-12-01');
    INSERT INTO product (project_id, name, price, kind)
        VALUES (project, 'Учебный набор монет', 149, 'CURRENCY')
        RETURNING product_id INTO item;
    INSERT INTO purchase (project_id, player_id, product_id, purchase_date, amount)
        VALUES (project, first_player, item, '2026-11-25 12:00:00+03', 149);
    INSERT INTO liveops_event (project_id, name, type, start_date, end_date, hypothesis)
        VALUES (project, 'Учебное событие', 'TOURNAMENT',
                '2026-12-02 00:00:00+03', '2026-12-10 00:00:00+03',
                'Рейтинг может повысить число повторных сессий')
        RETURNING event_id INTO event;
    INSERT INTO leaderboard_entry (project_id, event_id, player_id, score)
        VALUES (project, event, first_player, 100), (project, event, second_player, 80);
    INSERT INTO reward_item (project_id, name, weight, is_rare) VALUES
        (project, 'Обычная награда', 10, false),
        (project, 'Редкая награда', 1, true);
    INSERT INTO metric_snapshot
        (project_id, publication_id, period_start, period_end, d1, d7, arpu, arppu, cpi)
        VALUES (project, beta_publication, '2026-11-24', '2026-12-02', 0.5, 0.5, 74.5, 149, 45);
END;
$$;
COMMIT;
