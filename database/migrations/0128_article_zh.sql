-- 「热点台」的中文呈现：本地模型给每篇稿子补一条中文标题、一句中文摘要和一个方向标签。
-- 与 articles 分表存放：它是本机模型的产出、可随时重算，不参与站点原有的发布链路。
CREATE TABLE IF NOT EXISTS article_zh (
  article_id text PRIMARY KEY REFERENCES articles(id) ON DELETE CASCADE,
  title_zh text NOT NULL,
  summary_zh text NOT NULL,
  topic text NOT NULL,
  model text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
