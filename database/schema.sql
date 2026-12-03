-- PostgreSQL 18. Apply once to an empty database with ON_ERROR_STOP enabled.
BEGIN;
CREATE SCHEMA studio;
SET LOCAL search_path TO studio, public;

CREATE TABLE role (
    role_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name varchar(100) NOT NULL UNIQUE CHECK (btrim(name) <> ''),
    department varchar(100) NOT NULL
);

CREATE TABLE employee (
    employee_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name varchar(200) NOT NULL CHECK (btrim(full_name) <> ''),
    role_id bigint NOT NULL REFERENCES role(role_id),
    hire_date date NOT NULL,
    is_active boolean NOT NULL DEFAULT true
);

CREATE TABLE stage (
    stage_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name varchar(100) NOT NULL UNIQUE,
    seq_no smallint NOT NULL UNIQUE CHECK (seq_no BETWEEN 1 AND 6),
    exit_criteria text NOT NULL
);

CREATE TABLE game_project (
    project_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    title varchar(200) NOT NULL CHECK (btrim(title) <> ''),
    genre varchar(100) NOT NULL,
    monetization_model varchar(30) NOT NULL
        CHECK (monetization_model IN ('F2P_IAP', 'F2P_ADS', 'F2P_HYBRID', 'PAID')),
    producer_id bigint NOT NULL REFERENCES employee(employee_id),
    current_stage_id bigint NOT NULL REFERENCES stage(stage_id),
    start_date date NOT NULL
);

CREATE TABLE stage_gate_decision (
    decision_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id bigint NOT NULL REFERENCES game_project(project_id),
    stage_id bigint NOT NULL REFERENCES stage(stage_id),
    decided_by bigint NOT NULL REFERENCES employee(employee_id),
    decision_date timestamptz NOT NULL DEFAULT current_timestamp,
    result varchar(10) NOT NULL CHECK (result IN ('GO', 'RETURN')),
    comment text NOT NULL DEFAULT ''
);

CREATE TABLE sprint (
    sprint_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id bigint NOT NULL REFERENCES game_project(project_id),
    number integer NOT NULL CHECK (number > 0),
    start_date date NOT NULL,
    end_date date NOT NULL CHECK (end_date >= start_date),
    capacity_hours integer NOT NULL CHECK (capacity_hours > 0),
    UNIQUE (project_id, number),
    UNIQUE (project_id, sprint_id)
);

CREATE TABLE task (
    task_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id bigint NOT NULL REFERENCES game_project(project_id),
    stage_id bigint NOT NULL REFERENCES stage(stage_id),
    sprint_id bigint,
    assignee_id bigint NOT NULL REFERENCES employee(employee_id),
    title varchar(200) NOT NULL CHECK (btrim(title) <> ''),
    duration_days integer NOT NULL CHECK (duration_days > 0),
    cost_hours integer NOT NULL CHECK (cost_hours > 0),
    priority_value integer NOT NULL CHECK (priority_value >= 0),
    status varchar(20) NOT NULL DEFAULT 'BACKLOG'
        CHECK (status IN ('BACKLOG', 'IN_PROGRESS', 'REVIEW', 'DONE')),
    UNIQUE (project_id, task_id),
    FOREIGN KEY (project_id, sprint_id) REFERENCES sprint(project_id, sprint_id)
);

CREATE TABLE task_dependency (
    project_id bigint NOT NULL REFERENCES game_project(project_id),
    task_id bigint NOT NULL,
    predecessor_id bigint NOT NULL,
    PRIMARY KEY (task_id, predecessor_id),
    CHECK (task_id <> predecessor_id),
    FOREIGN KEY (project_id, task_id) REFERENCES task(project_id, task_id),
    FOREIGN KEY (project_id, predecessor_id) REFERENCES task(project_id, task_id)
);

CREATE TABLE build (
    build_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id bigint NOT NULL REFERENCES game_project(project_id),
    version varchar(40) NOT NULL,
    build_type varchar(20) NOT NULL
        CHECK (build_type IN ('PROTOTYPE', 'ALPHA', 'BETA', 'RELEASE')),
    platform varchar(20) NOT NULL CHECK (platform IN ('ANDROID', 'IOS')),
    commit_hash varchar(64) NOT NULL CHECK (commit_hash ~ '^[0-9a-f]{7,64}$'),
    created_at timestamptz NOT NULL DEFAULT current_timestamp,
    UNIQUE (project_id, version, platform),
    UNIQUE (project_id, build_id)
);

CREATE TABLE defect (
    defect_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id bigint NOT NULL REFERENCES game_project(project_id),
    build_id bigint NOT NULL,
    reporter_id bigint NOT NULL REFERENCES employee(employee_id),
    task_id bigint,
    severity varchar(20) NOT NULL
        CHECK (severity IN ('LOW', 'MEDIUM', 'HIGH', 'CRITICAL')),
    status varchar(20) NOT NULL DEFAULT 'OPEN'
        CHECK (status IN ('OPEN', 'IN_PROGRESS', 'FIXED', 'CLOSED')),
    created_at timestamptz NOT NULL DEFAULT current_timestamp,
    FOREIGN KEY (project_id, build_id) REFERENCES build(project_id, build_id),
    FOREIGN KEY (project_id, task_id) REFERENCES task(project_id, task_id)
);

CREATE TABLE store_channel (
    channel_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name varchar(100) NOT NULL UNIQUE,
    commission_rate numeric(5,4) NOT NULL CHECK (commission_rate BETWEEN 0 AND 1)
);

CREATE TABLE publication (
    publication_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id bigint NOT NULL REFERENCES game_project(project_id),
    build_id bigint NOT NULL,
    channel_id bigint NOT NULL REFERENCES store_channel(channel_id),
    region varchar(10) NOT NULL,
    kind varchar(20) NOT NULL CHECK (kind IN ('BETA', 'RELEASE')),
    published_at timestamptz NOT NULL DEFAULT current_timestamp,
    UNIQUE (build_id, channel_id, region, kind),
    UNIQUE (project_id, publication_id),
    FOREIGN KEY (project_id, build_id) REFERENCES build(project_id, build_id)
);

CREATE TABLE player (
    player_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id bigint NOT NULL REFERENCES game_project(project_id),
    channel_id bigint REFERENCES store_channel(channel_id),
    install_date date NOT NULL,
    country char(2) NOT NULL CHECK (country ~ '^[A-Z]{2}$'),
    install_cost numeric(12,2) NOT NULL
        CHECK (install_cost >= 0 AND install_cost < 'Infinity'::numeric),
    UNIQUE (project_id, player_id)
);

CREATE TABLE player_activity (
    player_id bigint NOT NULL REFERENCES player(player_id),
    activity_date date NOT NULL,
    PRIMARY KEY (player_id, activity_date)
);

CREATE TABLE product (
    product_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id bigint NOT NULL REFERENCES game_project(project_id),
    name varchar(150) NOT NULL,
    price numeric(12,2) NOT NULL CHECK (price >= 0 AND price < 'Infinity'::numeric),
    kind varchar(30) NOT NULL CHECK (kind IN ('CURRENCY', 'ITEM', 'SUBSCRIPTION')),
    UNIQUE (project_id, product_id)
);

CREATE TABLE purchase (
    purchase_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id bigint NOT NULL REFERENCES game_project(project_id),
    player_id bigint NOT NULL,
    product_id bigint NOT NULL,
    purchase_date timestamptz NOT NULL,
    amount numeric(12,2) NOT NULL CHECK (amount > 0 AND amount < 'Infinity'::numeric),
    FOREIGN KEY (project_id, player_id) REFERENCES player(project_id, player_id),
    FOREIGN KEY (project_id, product_id) REFERENCES product(project_id, product_id)
);

CREATE TABLE liveops_event (
    event_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id bigint NOT NULL REFERENCES game_project(project_id),
    name varchar(150) NOT NULL,
    type varchar(30) NOT NULL,
    start_date timestamptz NOT NULL,
    end_date timestamptz NOT NULL CHECK (end_date > start_date),
    hypothesis text NOT NULL,
    UNIQUE (project_id, event_id)
);

CREATE TABLE leaderboard_entry (
    project_id bigint NOT NULL REFERENCES game_project(project_id),
    event_id bigint NOT NULL,
    player_id bigint NOT NULL,
    score bigint NOT NULL CHECK (score >= 0),
    PRIMARY KEY (event_id, player_id),
    FOREIGN KEY (project_id, event_id) REFERENCES liveops_event(project_id, event_id),
    FOREIGN KEY (project_id, player_id) REFERENCES player(project_id, player_id)
);

CREATE TABLE reward_item (
    item_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id bigint NOT NULL REFERENCES game_project(project_id),
    name varchar(150) NOT NULL,
    weight integer NOT NULL CHECK (weight > 0),
    is_rare boolean NOT NULL
);

CREATE TABLE metric_snapshot (
    snapshot_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id bigint NOT NULL REFERENCES game_project(project_id),
    publication_id bigint,
    period_start date NOT NULL,
    period_end date NOT NULL CHECK (period_end >= period_start),
    d1 numeric(7,6) CHECK (d1 BETWEEN 0 AND 1),
    d7 numeric(7,6) CHECK (d7 BETWEEN 0 AND 1),
    arpu numeric(16,4) CHECK (arpu >= 0 AND arpu < 'Infinity'::numeric),
    arppu numeric(16,4) CHECK (arppu >= 0 AND arppu < 'Infinity'::numeric),
    cpi numeric(16,4) CHECK (cpi >= 0 AND cpi < 'Infinity'::numeric),
    ltv numeric(16,4) CHECK (ltv >= 0 AND ltv < 'Infinity'::numeric),
    roi numeric(16,6) CHECK (roi >= 0 AND roi < 'Infinity'::numeric),
    FOREIGN KEY (project_id, publication_id)
        REFERENCES publication(project_id, publication_id),
    CHECK (roi IS NULL OR (cpi IS NOT NULL AND cpi > 0 AND ltv IS NOT NULL))
);

-- Additional indexes serve the five algorithms and common project queries.
CREATE INDEX ix_employee_role ON employee(role_id);
CREATE INDEX ix_project_producer ON game_project(producer_id);
CREATE INDEX ix_gate_project_date ON stage_gate_decision(project_id, decision_date);
CREATE INDEX ix_task_project_status ON task(project_id, status);
CREATE INDEX ix_task_sprint ON task(project_id, sprint_id);
CREATE INDEX ix_task_assignee ON task(assignee_id);
CREATE INDEX ix_dependency_predecessor ON task_dependency(project_id, predecessor_id);
CREATE INDEX ix_defect_build_status ON defect(build_id, status);
CREATE INDEX ix_publication_channel ON publication(channel_id);
CREATE INDEX ix_player_cohort ON player(project_id, install_date);
CREATE INDEX ix_purchase_player_date ON purchase(player_id, purchase_date);
CREATE INDEX ix_purchase_product ON purchase(project_id, product_id);
CREATE INDEX ix_event_dates ON liveops_event(project_id, start_date, end_date);
CREATE INDEX ix_leaderboard_top ON leaderboard_entry(event_id, score DESC, player_id ASC);
CREATE INDEX ix_leaderboard_player ON leaderboard_entry(project_id, player_id);
CREATE INDEX ix_reward_project ON reward_item(project_id, is_rare);
CREATE INDEX ix_snapshot_period ON metric_snapshot(project_id, period_start, period_end);

COMMENT ON COLUMN metric_snapshot.ltv IS
    'Forecast revenue per player for days 0-90, RUB/player; not profit.';
COMMENT ON COLUMN metric_snapshot.roi IS
    'Legacy field: LTV/CPI ratio, not net ROI. NULL when CPI is zero or ratio is unknown.';
COMMENT ON COLUMN metric_snapshot.arpu IS 'RUB/player';
COMMENT ON COLUMN metric_snapshot.arppu IS 'RUB/paying player';
COMMENT ON COLUMN metric_snapshot.cpi IS 'RUB/install';
COMMENT ON COLUMN player.install_cost IS 'Acquisition cost in RUB';
COMMENT ON COLUMN purchase.amount IS 'Actual purchase amount in RUB';
COMMENT ON COLUMN product.price IS 'Catalog price in RUB';
COMMENT ON COLUMN store_channel.commission_rate IS 'Fraction from 0 to 1; not a percentage';

COMMIT;
