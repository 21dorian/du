<?php
// ---------- 4.6 : messages aux participants (file d'envoi, programmation, suivi) ; liste d'attente et revente ----------
return [
    "ALTER TABLE messages ADD COLUMN status VARCHAR(10) NOT NULL DEFAULT 'sent', ADD COLUMN scheduled_at DATETIME NULL, ADD COLUMN started_at DATETIME NULL, ADD COLUMN finished_at DATETIME NULL, ADD COLUMN source VARCHAR(12) NULL, ADD INDEX st (status, scheduled_at)",
    "CREATE TABLE IF NOT EXISTS message_recipients (
        id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
        message_id INT UNSIGNED NOT NULL,
        email VARCHAR(190) NOT NULL,
        first_name VARCHAR(120) NULL,
        last_name VARCHAR(120) NULL,
        order_id INT UNSIGNED NULL,
        state VARCHAR(8) NOT NULL DEFAULT 'todo',
        error VARCHAR(255) NULL,
        sent_at DATETIME NULL,
        UNIQUE KEY me (message_id, email), INDEX(message_id, state)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4",
    "ALTER TABLE resales ADD COLUMN cancelled_by VARCHAR(10) NULL",
];
