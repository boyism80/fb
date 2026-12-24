using Http.Extension;
using Http.Model;
using Http.Service;
using Newtonsoft.Json;

namespace Http.Reepository
{
    public class WhisperBlockRepository : RedisValueRepository<WhisperBlock, WhisperBlockKey>
    {
        public WhisperBlockRepository(DbContext dbContext,
            RedisService redisService,
            RedisDistributedLockService distributedLock,
            WriteBackService dbExecuteService) : base(dbContext, redisService, distributedLock, dbExecuteService)
        {
        }

        public async Task<WhisperBlock> Get(uint world, uint user)
        {
            return await base.Get(world, new WhisperBlockKey { User = user });
        }

        protected override string OnSelect(WhisperBlockKey key)
        {
            return $"""
                SELECT * FROM `whisper_block`
                WHERE `user` = {key.User}
                LIMIT 1;
                """;
        }

        protected override WhisperBlockKey GetKeyFromRow(WhisperBlock row)
        {
            return new WhisperBlockKey { User = row.User };
        }

        protected override string OnUpsert(WhisperBlock value)
        {
            return $"""
                INSERT INTO `whisper_block` (
                    `user`,
                    `names`,
                    `revision`,
                    `created_date`,
                    `updated_date`)
                VALUES (
                    {value.User.Escape()},
                    {JsonConvert.SerializeObject(value.Names).Escape()},
                    {value.Revision.Escape()},
                    {value.CreatedDate.Escape()},
                    {value.UpdatedDate.Escape()})
                ON DUPLICATE KEY UPDATE
                    `names`=VALUES(`names`),
                    `revision`=VALUES(`revision`),
                    `updated_date`=VALUES(`updated_date`);
                """;
        }
    }
}
