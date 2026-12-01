
-- FR 1.3.1 - Manage Members and Memberships
-- Add account activation/deactivation support.
--
-- Run this migration once on an existing FitTrack database.
-- Do not run it if UserAccount.IsActive already exists.

USE fittrack;

ALTER TABLE UserAccount
ADD COLUMN IsActive BOOLEAN NOT NULL DEFAULT TRUE;

-- Confirm the column was added.
DESCRIBE UserAccount;

-- Verify member account statuses.
SELECT UserId, Name, Email, Role, IsActive
FROM UserAccount
WHERE Role = 'MEMBER'
ORDER BY UserId;
