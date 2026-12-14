// 周报/月报的读写接口。报告正文由 report-gen.ts 生成，这里只做分发与手动重算。
import type { FastifyInstance } from "fastify";
import { generateReport, getReport, listReports } from "../lib/report-gen.ts";

export function registerReports(app: FastifyInstance) {
  app.get("/api/live/reports", async (req, reply) => {
    const q = req.query as { limit?: string };
    const limit = Math.min(Math.max(Number(q.limit ?? 24) || 24, 1), 100);
    const rows = await listReports(limit);
    // 列表不带正文，避免一次拖几百 KB。
    return reply.header("Cache-Control", "no-store").send({
      reports: rows.map(({ body_md, ...rest }) => ({ ...rest, length: body_md.length })),
    });
  });

  app.get("/api/live/reports/:id", async (req, reply) => {
    const { id } = req.params as { id: string };
    const report = await getReport(id);
    if (!report) return reply.code(404).send({ error: "没有这份报告" });
    return reply.header("Cache-Control", "no-store").send(report);
  });

  app.post("/api/live/reports", async (req, reply) => {
    const body = (req.body ?? {}) as { kind?: string; force?: boolean };
    const kind = body.kind === "monthly" ? "monthly" : "weekly";
    try {
      const report = await generateReport(kind, { force: body.force === true });
      if (!report) return reply.code(409).send({ error: "该周期没有条目，没法出报告" });
      return reply.header("Cache-Control", "no-store").send({ id: report.id, title: report.title, item_count: report.item_count });
    } catch (error) {
      return reply.code(409).send({ error: (error as Error).message });
    }
  });
}