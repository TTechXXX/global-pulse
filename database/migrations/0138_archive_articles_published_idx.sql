-- 周报/月报按时间区间查快照。
CREATE INDEX CONCURRENTLY IF NOT EXISTS archive_articles_published_idx ON archive_articles (published_at DESC);