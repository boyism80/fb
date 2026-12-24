ALTER TABLE `option`
  ADD COLUMN `profile` tinyint unsigned NOT NULL DEFAULT 1 COMMENT 'Whether other players see the spouse and clan on the profile page' AFTER `super_hide`;
