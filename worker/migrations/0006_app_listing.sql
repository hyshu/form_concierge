-- Existing surveys, including contact forms, remain off the app list.
ALTER TABLE surveys
ADD COLUMN app_listed INTEGER NOT NULL DEFAULT 0 CHECK (app_listed IN (0, 1));
