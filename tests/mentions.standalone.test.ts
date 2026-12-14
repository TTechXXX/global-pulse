// Names in the site's own text (a summary, an event's overview, a report's paragraphs) link to the page
// about them: a country's or organisation's topic. Only the first mention on a page links, a longer name
// wins over a name inside it, and a Latin name must stand as a whole word.
import assert from "node:assert/strict";
import { test } from "node:test";
import { linkMentions, mentionedTargets, withoutSharedNames, type MentionRun, type MentionTarget } from "@aihot/contracts/mentions";

const targets: MentionTarget[] = [
  { href: "/topics/united-states", names: ["美国", "United States", "US"] },
  { href: "/topics/european-union", names: ["欧盟", "European Union", "EU"] },
  { href: "/topics/china", names: ["中国", "China"] },
  { href: "/topics/israel", names: ["以色列", "Israel"] },
  { href: "/topics/iran", names: ["伊朗", "Iran"] },
  { href: "/topics/united-nations", names: ["联合国", "UN"] },
  { href: "/topics/nato", names: ["北约", "NATO"] },
  { href: "/topics/saudi-arabia", names: ["沙特阿拉伯", "Saudi Arabia"] },
];

/** The linked runs of each text as "[name→href]" between plain strings. */
const show = (runs: MentionRun[][]) => runs.map((r) => r.map((x) => (typeof x === "string" ? x : `[${x.text}→${x.href}]`)).join(""));

test("the longest name wins, and only the first mention of each page links", () => {
  assert.deepEqual(show(linkMentions(["美国宣布对欧盟加征关税，欧盟表示将反制。", "美国 与 欧盟 继续谈判。"], targets)), [
    "[美国→/topics/united-states]宣布对[欧盟→/topics/european-union]加征关税，欧盟表示将反制。",
    "美国 与 欧盟 继续谈判。",
  ]);
});

test("a Latin name stands as a whole word; a Chinese one needs no boundary", () => {
  assert.deepEqual(show(linkMentions(["USAID 不是 United States，UNICEF 里的 UN 也不算。以色列发布声明。"], targets)), [
    "USAID 不是 [United States→/topics/united-states]，UNICEF 里的 [UN→/topics/united-nations] 也不算。[以色列→/topics/israel]发布声明。",
  ]);
});

test("a name followed by a Latin word is the start of a longer name and does not link", () => {
  assert.deepEqual(show(linkMentions(["China Daily 报道，China 否认。NATO 与 North Atlantic 无关"], targets)), [
    "China Daily 报道，[China→/topics/china] 否认。[NATO→/topics/nato] 与 North Atlantic 无关",
  ]);
  // A shorter name inside the longer one is part of it too, and its page still links at its next mention.
  const organisations = [{ href: "/topics/united-nations", names: ["联合国", "UN"] }, { href: "/topics/un-news", names: ["UN News"] }];
  assert.deepEqual(show(linkMentions(["联合国 UN News 发布报告，UN News 又说，联合国回应"], organisations)), [
    "联合国 [UN News→/topics/un-news] 发布报告，UN News 又说，[联合国→/topics/united-nations]回应",
  ]);
});

test("spaces and hyphens inside a name may differ from how the text writes it", () => {
  assert.deepEqual(show(linkMentions(["Saudi-Arabia 的石油出口回升，Saudi Arabia 维持减产"], targets)), [
    "[Saudi-Arabia→/topics/saudi-arabia] 的石油出口回升，Saudi Arabia 维持减产",
  ]);
});

test("a name without a version number must match its case exactly", () => {
  assert.deepEqual(show(linkMentions(["us 的关税与 US 的立场"], targets)), ["us 的关税与 [US→/topics/united-states] 的立场"]);
});

test("a text links at most `perText` names; a name it has no room for links at its next mention", () => {
  assert.deepEqual(show(linkMentions(["美国、欧盟、中国和以色列", "美国 和 以色列"], targets, 2)), [
    "[美国→/topics/united-states]、[欧盟→/topics/european-union]、中国和以色列",
    "美国 和 [以色列→/topics/israel]",
  ]);
});

test("an address in the text is one link, short as X shows it, and no name inside it links", () => {
  const withBank = [...targets, { href: "/topics/worldbank", names: ["World Bank"] }];
  assert.deepEqual(show(linkMentions(["过去一年，https://worldbank.org 的报告显示，World Bank 下调了预测。", "见 https://www.un.org/press/en/2026/report.html。"], withBank)), [
    "过去一年，[worldbank.org→https://worldbank.org] 的报告显示，[World Bank→/topics/worldbank] 下调了预测。",
    "见 [un.org/press/en/2026/report.h…→https://www.un.org/press/en/2026/report.html]。",
  ]);
});

test("missing texts keep their place", () => {
  assert.deepEqual(show(linkMentions([null, "中国", undefined], targets)), ["", "[中国→/topics/china]", ""]);
});

test("a name two pages claim links to neither, but a shorter name inside it does not link there either", () => {
  const shared = withoutSharedNames([
    { href: "/topics/nato", names: ["北约", "NATO"] },
    { href: "/topics/defence", names: ["NATO"] },
  ]);
  assert.deepEqual(shared, [
    { href: "/topics/nato", names: ["北约"] },
    { href: null, names: ["NATO"] },
  ]);
  const ali = withoutSharedNames([{ href: "/a", names: ["中国"] }, { href: "/b", names: ["中国"] }, { href: "/c", names: ["中方"] }]);
  assert.deepEqual(show(linkMentions(["中国发布声明，中方回应"], ali)), ["中国发布声明，[中方→/c]回应"]);
});

test("a page is sent only the targets its texts name, with the names it found", () => {
  assert.deepEqual(mentionedTargets(["美国与欧盟就关税谈判"], targets), [
    { href: "/topics/united-states", names: ["美国"] },
    { href: "/topics/european-union", names: ["欧盟"] },
  ]);
});

// The api sends a page only the targets its texts name (mentionedTargets); the page links with those.
// A name that holds its place without linking (a shorter name before a Latin one) must reach the page too,
// or the page links the shorter name inside it.
test("a page linking with the targets sent for it links exactly as with the whole list", () => {
  const all = [...targets, { href: "/topics/nato-summit", names: ["北约峰会"] }];
  const pages = [
    ["北约峰会 开幕，NATO 说"],
    ["United States 与欧盟就关税谈判", "美国说 NATO 与 UN 都在"],
    ["USAID 不是 United States，UNICEF 里的 UN 也不算。"],
  ];
  for (const texts of pages) assert.deepEqual(show(linkMentions(texts, mentionedTargets(texts, all))), show(linkMentions(texts, all)), texts[0]);
  assert.deepEqual(show(linkMentions(pages[0], mentionedTargets(pages[0], all))), ["[北约峰会→/topics/nato-summit] 开幕，[NATO→/topics/nato] 说"]);
});