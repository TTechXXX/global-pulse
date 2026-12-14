-- 地球上的红点要落在国家上，所以每篇稿子补一个所属国家（中文名）。
ALTER TABLE article_zh ADD COLUMN country text;
