-- 稿件本体只留 7 天，但周报/月报和溯源需要它，所以归档时压成一条轻量快照永久留着：
-- 标题（中/原）、一句摘要、方向、国家、来源、原文链接。一条不到 1KB。
CREATE TABLE IF NOT EXISTS archive_articles (
  id text PRIMARY KEY,
  url text NOT NULL,
  source text,
  title text NOT NULL,
  title_zh text,
  summary_zh text,
  topic text,
  country text,
  country_code text,
  published_at timestamptz,
  archived_at timestamptz NOT NULL DEFAULT now()
);