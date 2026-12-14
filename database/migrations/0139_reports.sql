-- 周报与月报：正文存 Markdown，另存统计口径，便于页面上直接渲染和回溯。
-- 表名避开 AIHOT 自带的 reports（那是它自己的编辑流水线用的）。
CREATE TABLE IF NOT EXISTS pulse_reports (
  id text PRIMARY KEY,
  kind text NOT NULL,
  period_start date NOT NULL,
  period_end date NOT NULL,
  title text NOT NULL,
  body_md text NOT NULL,
  item_count integer NOT NULL DEFAULT 0,
  model text,
  meta jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);
