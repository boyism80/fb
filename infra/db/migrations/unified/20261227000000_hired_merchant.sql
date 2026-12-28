CREATE TABLE `hired_merchant` (
  `id` BIGINT UNSIGNED NOT NULL,
  `world` INT UNSIGNED NOT NULL,
  `owner_id` INT UNSIGNED NOT NULL,
  `owner_name` VARCHAR(64) NOT NULL,
  `map` INT UNSIGNED NOT NULL,
  `x` SMALLINT UNSIGNED NOT NULL,
  `y` SMALLINT UNSIGNED NOT NULL,
  `direction` TINYINT UNSIGNED NOT NULL,
  `money` BIGINT UNSIGNED NOT NULL DEFAULT 0,
  `status` TINYINT UNSIGNED NOT NULL DEFAULT 0 COMMENT '0 active, 1 closed, 2 aborted',
  `managed_date` DATETIME(3) NOT NULL,
  `expire_date` DATETIME(3) NOT NULL,
  `created_date` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  `updated_date` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  `active_owner` INT UNSIGNED GENERATED ALWAYS AS (IF(`status` = 0, `owner_id`, NULL)) STORED COMMENT 'one active merchant per character',
  PRIMARY KEY (`id`),
  UNIQUE KEY `UX_HIRED_MERCHANT_OWNER` (`world`, `active_owner`),
  KEY `IX_HIRED_MERCHANT_EXPIRE` (`status`, `expire_date`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

ALTER TABLE `marketplace_listing`
  ADD COLUMN `merchant_id` BIGINT UNSIGNED NULL DEFAULT NULL COMMENT 'hired merchant that holds the item, NULL for the marketplace' AFTER `price`,
  ADD KEY `IX_MARKETPLACE_LISTING_MERCHANT` (`merchant_id`, `status`);

ALTER TABLE `marketplace_listing_archive`
  ADD COLUMN `merchant_id` BIGINT UNSIGNED NULL DEFAULT NULL AFTER `price`;
