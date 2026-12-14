-- 按方向筛左栏时走这个索引。
CREATE INDEX CONCURRENTLY IF NOT EXISTS article_zh_topic_idx ON article_zh (topic);
