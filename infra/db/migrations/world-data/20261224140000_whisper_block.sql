CREATE TABLE IF NOT EXISTS `whisper_block` (
  `user` int unsigned NOT NULL,
  `names` json NOT NULL COMMENT 'Names of the characters whose whispers this character refuses',
  `revision` bigint unsigned NOT NULL DEFAULT '0' COMMENT 'Order of the last applied change; an older change is ignored',
  `created_date` datetime(6) NOT NULL DEFAULT (UTC_TIMESTAMP(6)),
  `updated_date` datetime(6) NOT NULL DEFAULT (UTC_TIMESTAMP(6)),
  PRIMARY KEY (`user`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_bin;
