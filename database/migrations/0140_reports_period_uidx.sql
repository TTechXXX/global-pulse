-- 同一周期只留一份，重算时覆盖。
CREATE UNIQUE INDEX CONCURRENTLY IF NOT EXISTS pulse_reports_period_uidx ON pulse_reports (kind, period_start);
