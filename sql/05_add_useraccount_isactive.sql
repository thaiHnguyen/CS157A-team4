-- 05_add_useraccount_isactive.sql: FR 1.3.1 upgrade for an EXISTING database.
--
-- You only need this if your fittrack database was created before FR 1.3.1
-- and you don't want to reset it. 01_setup.sql and 02_fittrack_schema.sql
-- already create UserAccount.IsActive, so after a fresh setup you can skip it.
--
-- Safe to run more than once: it adds the column only if it is missing.
-- (MySQL 8 has no "ADD COLUMN IF NOT EXISTS", so it checks information_schema.)

USE fittrack;

SET @has_col = (
    SELECT COUNT(*) FROM information_schema.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE()
            AND TABLE_NAME   = 'UserAccount'
            AND COLUMN_NAME  = 'IsActive'
);

SET @ddl = IF(@has_col = 0,
    'ALTER TABLE UserAccount ADD COLUMN IsActive BOOLEAN NOT NULL DEFAULT TRUE AFTER CreatedAt',
    'SELECT ''UserAccount.IsActive already exists, nothing to do'' AS Result');

PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

-- Confirm: every account should be listed with IsActive = 1.
SELECT UserId, Name, Email, Role, IsActive
    FROM UserAccount
    ORDER BY UserId;
