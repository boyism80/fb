CREATE TABLE `nexon_account` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `name` varchar(16) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Lower case Nexon ID typed in the client',
  `pw` varchar(128) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Password hash',
  `created_date` datetime(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`id`),
  UNIQUE KEY `name` (`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
