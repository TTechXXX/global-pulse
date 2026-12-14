// The industry pack has to stay in step with itself: the prompts are free text, the vocabulary is typed.
// Failure cases: a tag added to taxonomy.ts but not to the whitelist the model may choose from; an item
// type the writing prompt offers but the schema rejects (or the score table has no weights for); a score
// row whose weights do not add up to ten; a category key the prompt asks for that the site does not have.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import path from "node:path";
import { test } from "node:test";
import { CATEGORIES, CATEGORY_TAGS, ENTITY_TAGS, ITEM_TYPES, TOPIC_TAGS } from "@aihot/industry/taxonomy";
import { CATEGORY_KEYS } from "@aihot/contracts/taxonomy";

const DIR = path.resolve(import.meta.dirname, "../industry/prompts");
const prompt = (name: string) => readFileSync(path.join(DIR, `${name}.md`), "utf8");

/** The comma-separated names that follow `prefix` on whichever line carries it. */
function listed(text: string, prefix: string): string[] {
  const line = text.split("\n").find((l) => l.includes(prefix));
  assert.ok(line, `no line carrying ${prefix}`);
  return line.slice(line.indexOf(prefix) + prefix.length).replace(/[。.]$/u, "").split("、");
}

test("the content-understanding whitelist is exactly the pack's vocabulary", () => {
  const text = prompt("content-understanding");
  assert.deepEqual(listed(text, "第一个必须从以下分类标签中选一个："), [...CATEGORY_TAGS]);
  assert.deepEqual(listed(text, "- 地区与议题："), [...TOPIC_TAGS]);
  assert.deepEqual(listed(text, "- 国家与机构："), [...ENTITY_TAGS]);
});

test("the structure prompt asks for the pack's categories and its variables carry the whitelists", () => {
  const text = prompt("structure");
  for (const key of CATEGORY_KEYS) assert.ok(CATEGORIES.some((c) => c.key === key), `${key} is a category key`);
  assert.match(text, /\{\{categoryGuide\}\}/u, "the category guidance is injected, not copied");
  assert.match(text, /\{\{categoryTags\}\}/u);
  assert.match(text, /\{\{topicTags\}\}/u);
  assert.match(text, /\{\{entityTags\}\}/u);
  assert.match(text, /\{\{entities\}\}/u);
  assert.doesNotMatch(text, /模型发布|产品更新|开源\/仓库/u, "no sample-industry tag survives in the prompt");
});

test("every item type the schema accepts is offered by the writer and weighted by the scorer", () => {
  const writer = prompt("content-understanding");
  for (const type of ITEM_TYPES) assert.match(writer, new RegExp("`" + type + "`", "u"), `${type} offered`);
  const rows = prompt("selection-score").split("\n").filter((l) => /^\|\s*[a-z_]+\s*\|/u.test(l));
  assert.deepEqual(rows.map((row) => row.split("|")[1]!.trim()), [...ITEM_TYPES], "one weight row per type, in order");
  for (const row of rows) {
    const cells = row.split("|").map((c) => c.trim()).filter(Boolean);
    const weights = cells.slice(1).map(Number);
    assert.equal(weights.length, 5, `${cells[0]}: five axes`);
    assert.ok(weights.every((w) => Number.isInteger(w) && w >= 0 && w <= 5), `${cells[0]}: integer weights 0–5`);
    assert.equal(weights.reduce((a, b) => a + b, 0), 10, `${cells[0]}: weights add up to ten, so the score stays 0–100`);
  }
});

test("the prompts name no other industry's vocabulary", () => {
  const samples = ["模型发布", "产品更新", "开源/仓库", "评测/基准", "大佬观点"];
  for (const file of ["content-understanding", "structure", "selection-score", "prefilter", "rules-domain", "rules-self-contained-title"]) {
    const text = prompt(file);
    for (const word of samples) assert.ok(!text.includes(word), `${file}.md still mentions ${word}`);
  }
});