// 这个行业的分类体系：类别、标签词表、主体（国家、机构）名录，以及防止张冠李戴的身份词典。
// 模型按这里的词表打标签，主题页（topics.json）按标签归类，筛选栏按类别分组。
// 换行业时：类别的 key 会出现在网址里（/all?category=…），上线后就不要再改；标签和名录可以随时增减。

/**
 * 网页上的类别（筛选栏、卡片角标、RSS 分类订阅）。key 是网址和接口里的身份，上线后不要改。
 * section 是日报里的分节标题（几个类别可以共用一节，按这里的顺序排）；guide 告诉结构抽取模型这一类收什么、
 * 和相邻类别的边界在哪（总的归类原则写在 prompts/structure.md 里）。
 * commentary 标出评论类（社论、专栏、解释性观点）：日报写过的事又有评论类的后续报道，只占一行快讯（报道它的信源够多时除外）。
 * 没归上类的资料在日报里放进第一个 key 为 industry 的类别所在的节（没有就放最后一节），所以把“综合与快讯”放在最后一节。
 * tagColor 是飞书推送卡片里跟在标题后面这一类小标签的颜色（飞书 text_tag 的颜色名）。
 * feedLabel 是分类 RSS 标题里的名字（不写就用 label）。公开接口、RSS 和 MCP 里要把一类并进另一类发布，写在站点设置里（site/site.ts 的 PUBLIC_CATEGORIES）。
 */
export const CATEGORIES = [
  { key: "politics", tagColor: "orange", label: "政治外交", feedLabel: "政治与外交", section: "政治与外交", guide: "国家、政府与国际组织的正式决定和表态：选举结果、任命与辞职、组阁、外交关系（建交、断交、召回大使）、条约与协议签署、峰会成果、承认与谴责、谈判进展。政策落到具体规则与罚则时归经济贸易或社会权利，纯军事行动归冲突与安全。" },
  { key: "conflict", tagColor: "red", label: "冲突安全", feedLabel: "冲突与安全", section: "冲突与安全", guide: "正在发生的武装冲突与安全事件：军事行动、空袭与导弹袭击、地面战与停火、伤亡与撤离、恐怖袭击、人质与交换、军控与核问题、情报与间谍案。冲突各方的战果宣传仍是冲突报道，不因此变成观点；冲突引发的油价与航运变化归经济贸易。" },
  { key: "economy", tagColor: "turquoise", label: "经济贸易", feedLabel: "经济与贸易", section: "经济与贸易", guide: "会影响价格、就业与跨境流动的事：宏观经济数据（GDP、通胀、就业、贸易额）、央行利率与货币政策、股市债市汇市与大宗商品、关税与出口管制、制裁清单、贸易协定、企业并购与重大投资、供应链与航运中断、主权债务与救助。" },
  { key: "climate", tagColor: "green", label: "气候环境", feedLabel: "气候与环境", section: "气候与环境", guide: "天气与地球本身带来的事，以及应对它的政策：极端天气、洪水、地震、山火、干旱与热浪、粮食与水危机、气候谈判与减排承诺、能源转型与电网、生物多样性与污染。灾害发生后的救援与伤亡统计归这一类；灾后重建的财政决定归经济贸易。" },
  { key: "society", tagColor: "violet", label: "社会权利", feedLabel: "社会与权利", section: "社会与权利", guide: "人怎么生活、权利怎么被对待：移民与难民、边境与遣返、司法审判与刑罚、警察与治安、抗议与社会运动、劳工与罢工、教育与医疗体系、宗教与少数群体、性别与家庭、人口与老龄化。个人案件的判决归这一类；立法层面的规则归政治外交。" },
  { key: "tech", tagColor: "indigo", label: "科技前沿", feedLabel: "科技与前沿", section: "科技与前沿", guide: "技术本身的新事实：科学发现与航天、AI 模型与算力、芯片与半导体、平台治理与内容审核、网络安全与数据泄露、生物医学与公共卫生研究、能源与材料技术。技术引发的监管决定归政治外交，技术公司的商业动作归经济贸易。" },
  { key: "opinion", tagColor: "purple", label: "评论分析", section: "评论与分析", guide: "重点是作者的判断、解释与框架，而不是新发生：社论、专栏、评论、访谈观点、解释性长文（为什么重要、接下来会怎样）。有现场采访与新事实的调查报道归社会权利或冲突安全，不归这里；同一件事的评论若带来新的因果解释，仍可单独成条。", commentary: true },
  { key: "brief", tagColor: "grey", label: "综合快讯", feedLabel: "综合与快讯", section: "综合与快讯", guide: "确实是多条独立消息的汇总（早报、午间简报、一周回顾），或无法归入以上任何一类的消息。单条消息即使写得短，也按它的内容归类，不要因为篇幅放进这里。" },
] as const satisfies ReadonlyArray<{ key: string; tagColor: string; label: string; feedLabel?: string; section: string; guide: string; commentary?: true }>;

/**
 * 这个行业最受关注的一类发布：日报报头的“N 个新模型”、改分类后修订已出的报告都按它数。
 * 全球新闻没有对应的单一发布类型，设成 null，报头就不显示这个数。
 */
export const RELEASE: { category: string; tag: string; unit: string } | null = null;

/** 周报月报的总述可以直接写、不必在报道里找到出处的行业通用词（小写）。站名会自动算进去。 */
export const PLAIN_TERMS: readonly string[] = ["联合国", "欧盟", "北约", "欧佩克", "opec", "g7", "g20", "东盟", "非盟", "国际货币基金组织", "世界银行", "世界卫生组织"];

/**
 * 内容理解一步给每篇资料判的“内容类型”（写在 prompts/content-understanding.md 里，改了类型要同步改那份提示词）。
 * 评分提示词（prompts/selection-score.md）按类型给五个维度不同的权重。
 */
export const ITEM_TYPES = ["breaking_incident", "policy_decision", "election_politics", "economy_market", "research_report", "field_report", "analysis_opinion"] as const;

// ── 标签词表 ────────────────────────────────────────────────────────────────────────────

/** 每篇资料的第一个标签必须是这些“分类标签”之一。 */
export const CATEGORY_TAGS = [
  "突发事件", "军事冲突", "政策决定", "司法判决", "选举政局", "制裁/关税", "经济数据", "市场波动", "灾害事故", "气候/环境",
  "国际组织", "调查报道", "评论/观点", "科技/前沿", "公共卫生", "社会/权利", "其他",
] as const;

/** 可选的主题标签：地区与议题。地区标签一篇最多两个，读者靠它按地区看。 */
export const TOPIC_TAGS = [
  "北美", "拉美", "欧洲", "俄罗斯与东欧", "中东", "非洲", "南亚", "东亚", "东南亚", "大洋洲", "多边",
  "能源", "粮食", "航运", "芯片", "AI治理", "移民", "气候", "公共卫生", "军控", "供应链",
] as const;

/** 可选的实体标签（国家、国际组织）。 */
export const ENTITY_TAGS = [
  "美国", "中国", "俄罗斯", "乌克兰", "欧盟", "联合国", "北约", "以色列", "巴勒斯坦", "伊朗", "沙特阿拉伯", "土耳其",
  "印度", "日本", "韩国", "朝鲜", "英国", "德国", "法国", "巴西", "南非", "埃及", "尼日利亚", "墨西哥", "加拿大", "澳大利亚",
  "印度尼西亚", "巴基斯坦",
] as const;

/** 模型常写的近义词，统一成词表里的写法。 */
export const TAG_SYNONYMS: Readonly<Record<string, string>> = {
  战争: "军事冲突", 冲突: "军事冲突", 空袭: "军事冲突", 停火: "军事冲突", 交火: "军事冲突", 军事: "军事冲突",
  袭击: "突发事件", 爆炸: "突发事件", 枪击: "突发事件", 事故: "突发事件", 空难: "突发事件",
  灾害: "灾害事故", 地震: "灾害事故", 洪水: "灾害事故", 飓风: "灾害事故", 台风: "灾害事故", 山火: "灾害事故", 干旱: "灾害事故",
  制裁: "制裁/关税", 关税: "制裁/关税", 贸易战: "制裁/关税", 出口管制: "制裁/关税",
  选举: "选举政局", 公投: "选举政局", 政局: "选举政局", 政变: "选举政局", 组阁: "选举政局",
  gdp: "经济数据", 通胀: "经济数据", 通货膨胀: "经济数据", 利率: "经济数据", 就业: "经济数据", 失业率: "经济数据", 央行: "经济数据",
  股市: "市场波动", 油价: "市场波动", 汇率: "市场波动", 债券: "市场波动", 大宗商品: "市场波动", 金价: "市场波动",
  判决: "司法判决", 法院: "司法判决", 起诉: "司法判决", 定罪: "司法判决", 审判: "司法判决",
  政策: "政策决定", 法案: "政策决定", 立法: "政策决定", 行政令: "政策决定", 监管: "政策决定", 预算: "政策决定", 条约: "政策决定",
  峰会: "国际组织", 联合国: "国际组织", 峰会成果: "国际组织",
  调查: "调查报道", 特稿: "调查报道", 现场: "调查报道", 深度报道: "调查报道",
  评论: "评论/观点", 社论: "评论/观点", 专栏: "评论/观点", 分析: "评论/观点", 观点: "评论/观点", 访谈: "评论/观点", opinion: "评论/观点",
  ai: "科技/前沿", 人工智能: "科技/前沿", 芯片: "科技/前沿", 航天: "科技/前沿", 科研: "科技/前沿", 论文: "科技/前沿",
  疫情: "公共卫生", 病毒: "公共卫生", 卫生: "公共卫生", 疫苗: "公共卫生",
  移民: "社会/权利", 难民: "社会/权利", 人权: "社会/权利", 抗议: "社会/权利", 罢工: "社会/权利", 劳工: "社会/权利", 教育: "社会/权利", 医疗: "社会/权利",
  环境: "气候/环境", 生态: "气候/环境", 减排: "气候/环境",
  war: "军事冲突", election: "选举政局", sanctions: "制裁/关税", tariff: "制裁/关税", tariffs: "制裁/关税", protest: "社会/权利",
  migration: "社会/权利", refugee: "社会/权利", climate: "气候/环境", energy: "能源", supply: "供应链", shipping: "航运",
};

// ── 主体（国家、国际组织） ──────────────────────────────────────────────────────────────

/**
 * 主体主题：id → 显示名、卡片上显示的标签（null 表示只用 entity:<id> 归类）、别名。
 * aliases 给结构抽取模型看；orgNames 是这个主体对外发消息时用的机构名（政府、部门、通讯社），
 * 在它自己的主题页上读者知道说的是谁，可以省去；otherNames 是其他常见称呼。
 * 所有这些名字都用来认出说的是谁，比如把事实的主体对到发布方。
 */
export const ENTITIES: Record<string, { name: string; displayTag: string | null; aliases: string[]; orgNames?: string[]; otherNames?: string[] }> = {
  us: { name: "美国", displayTag: "美国", aliases: ["美国", "United States", "U.S.", "US", "USA", "America", "华盛顿", "白宫"], orgNames: ["White House", "U.S. Department of State", "United States Government", "美国政府", "白宫", "美国国务院", "美国财政部", "五角大楼"], otherNames: ["State Department", "Pentagon", "Congress", "美国国会"] },
  china: { name: "中国", displayTag: "中国", aliases: ["中国", "China", "Chinese", "中华人民共和国", "北京"], orgNames: ["中华人民共和国外交部", "中国外交部", "中国政府", "国务院", "新华社", "China's Foreign Ministry"], otherNames: ["商务部", "中国商务部", "国防部"] },
  russia: { name: "俄罗斯", displayTag: "俄罗斯", aliases: ["俄罗斯", "Russia", "Russian", "俄", "莫斯科"], orgNames: ["克里姆林宫", "俄罗斯政府", "Kremlin", "Government of Russia", "俄罗斯外交部"], otherNames: ["俄外交部", "塔斯社", "TASS"] },
  ukraine: { name: "乌克兰", displayTag: "乌克兰", aliases: ["乌克兰", "Ukraine", "Ukrainian", "基辅", "Kyiv", "Kiev"], orgNames: ["乌克兰总统办公室", "乌克兰政府", "Office of the President of Ukraine", "Kyiv Independent"], otherNames: ["乌军", "乌克兰武装部队"] },
  eu: { name: "欧盟", displayTag: "欧盟", aliases: ["欧盟", "欧洲联盟", "European Union", "EU", "布鲁塞尔"], orgNames: ["欧盟委员会", "European Commission", "欧洲议会", "European Parliament", "欧盟理事会", "Council of the EU"], otherNames: ["欧委会", "Eurostat", "欧盟统计局"] },
  un: { name: "联合国", displayTag: "联合国", aliases: ["联合国", "United Nations", "UN", "U.N.", "联合国安理会", "安理会"], orgNames: ["United Nations", "UN News", "联合国", "联合国秘书处", "UN Security Council"], otherNames: ["联合国大会", "联大", "UNICEF", "UNHCR", "世界粮食计划署", "WFP"] },
  nato: { name: "北约", displayTag: "北约", aliases: ["北约", "NATO", "北大西洋公约组织"], orgNames: ["NATO", "北约"], otherNames: ["北约总部", "北约秘书长"] },
  israel: { name: "以色列", displayTag: "以色列", aliases: ["以色列", "Israel", "Israeli", "特拉维夫", "耶路撒冷"], orgNames: ["以色列政府", "以色列国防军", "Israel Defense Forces", "IDF", "Government of Israel"], otherNames: ["以军", "以色列总理府"] },
  palestine: { name: "巴勒斯坦", displayTag: "巴勒斯坦", aliases: ["巴勒斯坦", "Palestine", "Palestinian", "加沙", "Gaza", "约旦河西岸", "West Bank"], orgNames: ["巴勒斯坦民族权力机构", "Palestinian Authority", "哈马斯", "Hamas"], otherNames: ["加沙卫生部", "Gaza health ministry"] },
  iran: { name: "伊朗", displayTag: "伊朗", aliases: ["伊朗", "Iran", "Iranian", "德黑兰", "Tehran"], orgNames: ["伊朗政府", "伊朗外交部", "Government of Iran", "Islamic Republic of Iran"], otherNames: ["伊朗革命卫队", "IRGC"] },
  saudi: { name: "沙特阿拉伯", displayTag: "沙特阿拉伯", aliases: ["沙特", "沙特阿拉伯", "Saudi", "Saudi Arabia", "利雅得", "Riyadh"], orgNames: ["沙特政府", "Government of Saudi Arabia"], otherNames: ["沙特阿美", "Aramco"] },
  turkey: { name: "土耳其", displayTag: "土耳其", aliases: ["土耳其", "Turkey", "Türkiye", "安卡拉", "Ankara"], orgNames: ["土耳其政府", "Government of Turkey", "土耳其外交部"], otherNames: ["埃尔多安政府"] },
  india: { name: "印度", displayTag: "印度", aliases: ["印度", "India", "Indian", "新德里", "New Delhi", "Delhi"], orgNames: ["印度政府", "Government of India", "印度外交部", "Ministry of External Affairs"], otherNames: ["印度人民党", "BJP"] },
  japan: { name: "日本", displayTag: "日本", aliases: ["日本", "Japan", "Japanese", "东京", "Tokyo"], orgNames: ["日本政府", "Government of Japan", "日本外务省", "Ministry of Foreign Affairs of Japan"], otherNames: ["自民党", "日本央行"] },
  "south-korea": { name: "韩国", displayTag: "韩国", aliases: ["韩国", "South Korea", "Korea", "首尔", "Seoul"], orgNames: ["韩国政府", "Government of South Korea", "韩国总统府"], otherNames: ["韩联社", "Yonhap"] },
  "north-korea": { name: "朝鲜", displayTag: "朝鲜", aliases: ["朝鲜", "North Korea", "DPRK", "平壤", "Pyongyang"], orgNames: ["朝鲜政府", "朝鲜中央通讯社", "KCNA"], otherNames: ["朝中社"] },
  uk: { name: "英国", displayTag: "英国", aliases: ["英国", "United Kingdom", "UK", "Britain", "British", "伦敦", "London"], orgNames: ["英国政府", "UK Government", "GOV.UK", "英国首相府", "英国外交部"], otherNames: ["唐宁街", "Downing Street", "BBC"] },
  germany: { name: "德国", displayTag: "德国", aliases: ["德国", "Germany", "German", "柏林", "Berlin"], orgNames: ["德国政府", "German Government", "德国总理府", "德国外交部"], otherNames: ["联邦议院", "Bundestag"] },
  france: { name: "法国", displayTag: "法国", aliases: ["法国", "France", "French", "巴黎", "Paris"], orgNames: ["法国政府", "Government of France", "法国总统府", "法国外交部"], otherNames: ["爱丽舍宫", "Élysée"] },
  brazil: { name: "巴西", displayTag: "巴西", aliases: ["巴西", "Brazil", "Brazilian", "巴西利亚", "Brasília"], orgNames: ["巴西政府", "Government of Brazil", "巴西总统府"], otherNames: ["巴西国会"] },
  "south-africa": { name: "南非", displayTag: "南非", aliases: ["南非", "South Africa", "Johannesburg", "Pretoria", "开普敦"], orgNames: ["南非政府", "Government of South Africa"], otherNames: ["非国大", "ANC"] },
  egypt: { name: "埃及", displayTag: "埃及", aliases: ["埃及", "Egypt", "Egyptian", "开罗", "Cairo"], orgNames: ["埃及政府", "Government of Egypt", "埃及外交部"], otherNames: ["苏伊士运河管理局"] },
  nigeria: { name: "尼日利亚", displayTag: "尼日利亚", aliases: ["尼日利亚", "Nigeria", "Nigerian", "阿布贾", "Abuja", "拉各斯", "Lagos"], orgNames: ["尼日利亚政府", "Government of Nigeria"], otherNames: [] },
  mexico: { name: "墨西哥", displayTag: "墨西哥", aliases: ["墨西哥", "Mexico", "Mexican", "墨西哥城", "Mexico City"], orgNames: ["墨西哥政府", "Government of Mexico"], otherNames: [] },
  canada: { name: "加拿大", displayTag: "加拿大", aliases: ["加拿大", "Canada", "Canadian", "渥太华", "Ottawa"], orgNames: ["加拿大政府", "Government of Canada"], otherNames: [] },
  australia: { name: "澳大利亚", displayTag: "澳大利亚", aliases: ["澳大利亚", "澳洲", "Australia", "Australian", "堪培拉", "Canberra", "悉尼", "Sydney"], orgNames: ["澳大利亚政府", "Australian Government"], otherNames: [] },
  indonesia: { name: "印度尼西亚", displayTag: "印度尼西亚", aliases: ["印度尼西亚", "印尼", "Indonesia", "Indonesian", "雅加达", "Jakarta"], orgNames: ["印度尼西亚政府", "Government of Indonesia"], otherNames: [] },
  pakistan: { name: "巴基斯坦", displayTag: "巴基斯坦", aliases: ["巴基斯坦", "Pakistan", "Islamabad", "伊斯兰堡", "卡拉奇", "Karachi"], orgNames: ["巴基斯坦政府", "Government of Pakistan", "巴基斯坦军方"], otherNames: [] },
  imf: { name: "国际货币基金组织", displayTag: null, aliases: ["国际货币基金组织", "IMF", "International Monetary Fund"], orgNames: ["IMF", "International Monetary Fund", "国际货币基金组织"], otherNames: [] },
  "world-bank": { name: "世界银行", displayTag: null, aliases: ["世界银行", "World Bank"], orgNames: ["World Bank", "世界银行"], otherNames: [] },
  who: { name: "世界卫生组织", displayTag: null, aliases: ["世界卫生组织", "WHO", "World Health Organization"], orgNames: ["WHO", "World Health Organization", "世界卫生组织"], otherNames: [] },
  opec: { name: "欧佩克", displayTag: null, aliases: ["欧佩克", "OPEC", "石油输出国组织", "OPEC+"], orgNames: ["OPEC", "欧佩克"], otherNames: [] },
  wto: { name: "世界贸易组织", displayTag: null, aliases: ["世界贸易组织", "WTO", "World Trade Organization"], orgNames: ["WTO", "World Trade Organization", "世界贸易组织"], otherNames: [] },
  icc: { name: "国际刑事法院", displayTag: null, aliases: ["国际刑事法院", "ICC", "International Criminal Court"], orgNames: ["ICC", "International Criminal Court", "国际刑事法院"], otherNames: [] },
};

/**
 * 身份词典：摘要和标题里出现的国家或机构，必须在原文里也出现过，否则退回原标题、丢掉摘要（防止模型张冠李戴，
 * 比如把俄乌冲突的伤亡数字写到以色列头上）。行业没有这个问题时可以留空数组。
 */
export const IDENTITY_LEXICON: ReadonlyArray<{ id: string; name: string; patterns: RegExp[] }> = [
  { id: "us", name: "美国", patterns: [/united states|\bu\.?s\.?a?\b|america|白宫|华盛顿|美国/i] },
  { id: "china", name: "中国", patterns: [/china|chinese|beijing|中国|北京|中共/i] },
  { id: "russia", name: "俄罗斯", patterns: [/russia|russian|kremlin|moscow|俄罗斯|莫斯科|克里姆林宫/i] },
  { id: "ukraine", name: "乌克兰", patterns: [/ukraine|ukrainian|kyiv|kiev|zelensk|乌克兰|基辅|泽连斯基/i] },
  { id: "eu", name: "欧盟", patterns: [/european union|\beu\b|brussels|european commission|欧盟|布鲁塞尔|欧委会/i] },
  { id: "un", name: "联合国", patterns: [/united nations|\bu\.?n\.?\b|联合国|安理会|security council/i] },
  { id: "nato", name: "北约", patterns: [/\bnato\b|北约/i] },
  { id: "israel", name: "以色列", patterns: [/israel|israeli|jerusalem|tel aviv|netanyahu|以色列|耶路撒冷|内塔尼亚胡/i] },
  { id: "palestine", name: "巴勒斯坦", patterns: [/palestin|gaza|west bank|hamas|巴勒斯坦|加沙|约旦河西岸|哈马斯/i] },
  { id: "iran", name: "伊朗", patterns: [/iran|iranian|tehran|伊朗|德黑兰/i] },
  { id: "saudi", name: "沙特阿拉伯", patterns: [/saudi|riyadh|沙特|利雅得/i] },
  { id: "turkey", name: "土耳其", patterns: [/t[uü]rkiye|\bturkey\b|ankara|erdogan|土耳其|安卡拉|埃尔多安/i] },
  { id: "india", name: "印度", patterns: [/india|indian|new delhi|modi|印度|新德里|莫迪/i] },
  { id: "japan", name: "日本", patterns: [/japan|japanese|tokyo|日本|东京/i] },
  { id: "south-korea", name: "韩国", patterns: [/south korea|seoul|韩国|首尔/i] },
  { id: "north-korea", name: "朝鲜", patterns: [/north korea|\bdprk\b|pyongyang|朝鲜|平壤/i] },
  { id: "uk", name: "英国", patterns: [/united kingdom|\bu\.?k\.?\b|britain|british|london|英国|伦敦/i] },
  { id: "germany", name: "德国", patterns: [/germany|german|berlin|德国|柏林/i] },
  { id: "france", name: "法国", patterns: [/france|french|paris|macron|法国|巴黎|马克龙/i] },
  { id: "brazil", name: "巴西", patterns: [/brazil|bras[ií]lia|s[ãa]o paulo|巴西|巴西利亚/i] },
  { id: "south-africa", name: "南非", patterns: [/south africa|johannesburg|cape town|南非|约翰内斯堡/i] },
  { id: "egypt", name: "埃及", patterns: [/egypt|cairo|suez|埃及|开罗|苏伊士/i] },
  { id: "nigeria", name: "尼日利亚", patterns: [/nigeria|abuja|lagos|尼日利亚/i] },
  { id: "mexico", name: "墨西哥", patterns: [/mexico|mexican|墨西哥/i] },
  { id: "canada", name: "加拿大", patterns: [/canada|canadian|ottawa|多伦多|加拿大/i] },
  { id: "australia", name: "澳大利亚", patterns: [/australia|australian|canberra|sydney|澳大利亚|澳洲/i] },
  { id: "indonesia", name: "印度尼西亚", patterns: [/indonesia|jakarta|印尼|印度尼西亚|雅加达/i] },
  { id: "pakistan", name: "巴基斯坦", patterns: [/pakistan|islamabad|karachi|巴基斯坦|伊斯兰堡/i] },
  { id: "imf", name: "国际货币基金组织", patterns: [/\bimf\b|international monetary fund|国际货币基金组织/i] },
  { id: "world-bank", name: "世界银行", patterns: [/world bank|世界银行/i] },
  { id: "who", name: "世界卫生组织", patterns: [/world health organization|世界卫生组织|\bWHO\b/] },
  { id: "opec", name: "欧佩克", patterns: [/\bopec\b|欧佩克|石油输出国组织/i] },
  { id: "wto", name: "世界贸易组织", patterns: [/\bwto\b|world trade organization|世界贸易组织/i] },
  { id: "icc", name: "国际刑事法院", patterns: [/\bicc\b|international criminal court|国际刑事法院/i] },
];

/** 这些域名上的公告，发布方就是对应的政府或机构（通讯社、公共广播不算）。 */
export const PUBLISHER_DOMAINS: ReadonlyArray<{ entityId: string; domains: readonly string[] }> = [
  { entityId: "us", domains: ["whitehouse.gov", "state.gov", "treasury.gov", "defense.gov"] },
  { entityId: "china", domains: ["gov.cn", "fmprc.gov.cn", "mofcom.gov.cn", "news.cn"] },
  { entityId: "russia", domains: ["kremlin.ru", "mid.ru"] },
  { entityId: "ukraine", domains: ["president.gov.ua", "mfa.gov.ua"] },
  { entityId: "eu", domains: ["ec.europa.eu", "europa.eu", "consilium.europa.eu"] },
  { entityId: "un", domains: ["un.org", "news.un.org"] },
  { entityId: "nato", domains: ["nato.int"] },
  { entityId: "israel", domains: ["gov.il", "idf.il"] },
  { entityId: "iran", domains: ["mfa.ir", "president.ir"] },
  { entityId: "saudi", domains: ["gov.sa", "spa.gov.sa"] },
  { entityId: "turkey", domains: ["gov.tr", "mfa.gov.tr"] },
  { entityId: "india", domains: ["mea.gov.in", "pib.gov.in"] },
  { entityId: "japan", domains: ["kantei.go.jp", "mofa.go.jp"] },
  { entityId: "south-korea", domains: ["president.go.kr", "mofa.go.kr"] },
  { entityId: "uk", domains: ["gov.uk"] },
  { entityId: "germany", domains: ["bundesregierung.de", "auswaertiges-amt.de"] },
  { entityId: "france", domains: ["elysee.fr", "diplomatie.gouv.fr"] },
  { entityId: "brazil", domains: ["gov.br"] },
  { entityId: "south-africa", domains: ["gov.za"] },
  { entityId: "canada", domains: ["canada.ca"] },
  { entityId: "australia", domains: ["gov.au", "dfat.gov.au"] },
  { entityId: "imf", domains: ["imf.org"] },
  { entityId: "world-bank", domains: ["worldbank.org"] },
  { entityId: "who", domains: ["who.int"] },
  { entityId: "wto", domains: ["wto.org"] },
];

/** 原文里的这些写法也算提到了对应主体。 */
export const IDENTITY_CONTEXT_ALIASES: ReadonlyArray<{ entityId: string; pattern: RegExp }> = [
  { entityId: "us", pattern: /@WhiteHouse\b|@StateDept\b/i },
  { entityId: "eu", pattern: /@EU_Commission\b|@EUCouncil\b/i },
  { entityId: "un", pattern: /@UN\b|@UN_News_Centre\b/i },
  { entityId: "nato", pattern: /@NATO\b/i },
  { entityId: "uk", pattern: /@10DowningStreet\b|@ukgov\b/i },
];