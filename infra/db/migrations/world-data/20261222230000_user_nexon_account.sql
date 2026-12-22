ALTER TABLE `user`
  ADD COLUMN `nexon_account` INT UNSIGNED NULL COMMENT 'nexon_account.id in the unified database, NULL when created without a Nexon ID' AFTER `name`,
  ADD KEY `nexon_account` (`nexon_account`);
