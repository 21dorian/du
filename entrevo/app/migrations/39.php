<?php
// ---------- 4.8 : contrôle d'accès pro (postes enrichis, opérateurs, doublons hors ligne, gestion des appareils) ----------
return [
    "ALTER TABLE access_points ADD COLUMN color VARCHAR(7) NULL, ADD COLUMN mode VARCHAR(4) NOT NULL DEFAULT 'in', ADD COLUMN check_id TINYINT(1) NOT NULL DEFAULT 0,
        ADD COLUMN min_age TINYINT UNSIGNED NULL, ADD COLUMN note VARCHAR(255) NULL, ADD COLUMN session_ids VARCHAR(255) NULL",
    "CREATE TABLE IF NOT EXISTS scan_operators (
        id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
        organizer_id INT UNSIGNED NOT NULL,
        event_id INT UNSIGNED NULL,
        name VARCHAR(80) NOT NULL,
        code VARCHAR(12) NOT NULL,
        ap_ids VARCHAR(255) NULL,
        can_search TINYINT(1) NOT NULL DEFAULT 1,
        can_exit TINYINT(1) NOT NULL DEFAULT 1,
        active TINYINT(1) NOT NULL DEFAULT 1,
        created_at DATETIME NOT NULL,
        last_used_at DATETIME NULL,
        UNIQUE KEY code (code), INDEX(organizer_id, event_id)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4",
    "CREATE TABLE IF NOT EXISTS scan_conflicts (
        id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
        event_id INT UNSIGNED NOT NULL,
        ticket_id INT UNSIGNED NULL,
        code VARCHAR(64) NOT NULL,
        holder VARCHAR(190) NULL,
        rate_name VARCHAR(190) NULL,
        device VARCHAR(64) NULL,
        device_name VARCHAR(60) NULL,
        ap_name VARCHAR(120) NULL,
        scanned_at DATETIME NOT NULL,
        first_device VARCHAR(60) NULL,
        first_ap VARCHAR(120) NULL,
        first_at DATETIME NULL,
        created_at DATETIME NOT NULL,
        INDEX(event_id, scanned_at)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4",
    "ALTER TABLE scan_devices ADD COLUMN name VARCHAR(60) NULL, ADD COLUMN operator_id INT UNSIGNED NULL, ADD COLUMN tickets INT NULL, ADD COLUMN data_at DATETIME NULL,
        ADD COLUMN app_v VARCHAR(12) NULL, ADD COLUMN wipe_at DATETIME NULL, ADD COLUMN wiped_at DATETIME NULL, ADD COLUMN revoked TINYINT(1) NOT NULL DEFAULT 0",
    "ALTER TABLE scans ADD COLUMN operator_id INT UNSIGNED NULL",
];
