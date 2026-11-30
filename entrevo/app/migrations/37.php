<?php
// ---------- 4.5 : annuler ou reporter un événement (ou une date) en masse, choix laissé à l'acheteur ----------
return [
    "ALTER TABLE events ADD COLUMN cancelled_at DATETIME NULL, ADD COLUMN postponed_from DATETIME NULL, ADD COLUMN change_note VARCHAR(255) NULL",
    "ALTER TABLE sessions ADD COLUMN cancelled_at DATETIME NULL, ADD COLUMN postponed_from DATETIME NULL",
    "CREATE TABLE IF NOT EXISTS event_changes (
        id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
        event_id INT UNSIGNED NOT NULL,
        session_id INT UNSIGNED NULL,
        kind VARCHAR(10) NOT NULL,
        old_starts_at DATETIME NULL,
        new_starts_at DATETIME NULL,
        new_venue VARCHAR(190) NULL,
        policy VARCHAR(12) NOT NULL,
        options VARCHAR(60) NOT NULL DEFAULT '',
        default_choice VARCHAR(10) NOT NULL DEFAULT 'refund',
        bonus_pct TINYINT UNSIGNED NOT NULL DEFAULT 0,
        refund_fees TINYINT(1) NOT NULL DEFAULT 1,
        deadline DATETIME NULL,
        reason VARCHAR(190) NOT NULL,
        message TEXT NULL,
        status VARCHAR(10) NOT NULL DEFAULT 'running',
        user_id INT UNSIGNED NULL,
        created_at DATETIME NOT NULL,
        finished_at DATETIME NULL,
        INDEX(event_id), INDEX(status)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4",
    "CREATE TABLE IF NOT EXISTS event_change_orders (
        id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
        change_id INT UNSIGNED NOT NULL,
        order_id INT UNSIGNED NOT NULL,
        state VARCHAR(10) NOT NULL DEFAULT 'todo',
        choice VARCHAR(10) NULL,
        target_session_id INT UNSIGNED NULL,
        chosen_by VARCHAR(10) NULL,
        amount INT NOT NULL DEFAULT 0,
        result VARCHAR(255) NULL,
        mailed_at DATETIME NULL,
        reminded_at DATETIME NULL,
        done_at DATETIME NULL,
        tries TINYINT UNSIGNED NOT NULL DEFAULT 0,
        UNIQUE KEY co (change_id, order_id), INDEX(order_id), INDEX(state)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4",
];
