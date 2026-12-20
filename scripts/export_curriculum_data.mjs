#!/usr/bin/env node
/**
 * Reproducible curriculum export & enrichment pipeline for haskell-learning-ipados.
 *
 * Reads ONLY from /home/antigravity/michaelshu1022-boop/haskell-learning (never mutates it)
 * and writes validated iPadOS monograph resources under:
 *   - HaskellLearning/Resources/Data/
 *   - HaskellLearning/Resources/Media/
 *
 * H-99 and offline GHCi JS bundles have been permanently removed.
 * Uses Node.js 22 built-in `module.stripTypeScriptTypes` — zero npm dependencies required.
 */

import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import { stripTypeScriptTypes } from 'node:module';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const TARGET_ROOT = path.resolve(__dirname, '..');
const SOURCE_ROOT = path.resolve(TARGET_ROOT, '../haskell-learning');

const DATA_OUT_DIR = path.join(TARGET_ROOT, 'HaskellLearning/Resources/Data');
const MEDIA_OUT_DIR = path.join(TARGET_ROOT, 'HaskellLearning/Resources/Media');

fs.mkdirSync(DATA_OUT_DIR, { recursive: true });
fs.mkdirSync(MEDIA_OUT_DIR, { recursive: true });

// Ensure legacy H-99 & JS directories never linger
const legacyH99 = path.join(DATA_OUT_DIR, 'h99_problems.json');
if (fs.existsSync(legacyH99)) fs.rmSync(legacyH99, { force: true });
const legacyJsDir = path.join(TARGET_ROOT, 'HaskellLearning/Resources/JS');
if (fs.existsSync(legacyJsDir)) fs.rmSync(legacyJsDir, { recursive: true, force: true });

/**
 * Load a TypeScript data module from SOURCE_ROOT in an isolated VM context
 * after stripping TypeScript syntax and import statements.
 */
function loadTsDataModule(relPath, extraGlobals = {}) {
  const absPath = path.join(SOURCE_ROOT, relPath);
  let code = fs.readFileSync(absPath, 'utf8');
  code = code.replace(/^import\s+[\s\S]*?from\s+['"][^'"]+['"];?\s*$/gm, '');
  let js = stripTypeScriptTypes(code, { mode: 'transform' });

  const exportedNames = [];
  js = js.replace(/^export\s+(const|let|var|function)\s+([A-Za-z0-9_$]+)/gm, (_, kw, name) => {
    exportedNames.push(name);
    return `${kw} ${name}`;
  });
  js = js.replace(/^export\s+\{[\s\S]*?\};?\s*$/gm, '');
  js += `\nmodule.exports = { ${exportedNames.join(', ')} };\n`;

  const mod = { exports: {} };
  const sandbox = vm.createContext({
    module: mod,
    exports: mod.exports,
    console,
    Date,
    Math,
    JSON,
    Map,
    Set,
    Array,
    Object,
    String,
    Number,
    Boolean,
    RegExp,
    Error,
    ...extraGlobals,
  });
  vm.runInContext(js, sandbox, { filename: absPath });
  return mod.exports;
}

function writeJson(filename, data) {
  const outPath = path.join(DATA_OUT_DIR, filename);
  fs.writeFileSync(outPath, JSON.stringify(data, null, 2) + '\n', 'utf8');
  return outPath;
}

// ============================================================================
// 1. Export all 14 LYAH chapters -> chapters.json
// ============================================================================
function exportChapters() {
  const chapters = [];
  for (let i = 1; i <= 14; i++) {
    const num = String(i).padStart(2, '0');
    const mod = loadTsDataModule(`src/data/chapters/ch${num}.ts`);
    const ch = mod[`ch${num}`];
    if (!ch || ch.id !== i) {
      throw new Error(`Failed to load chapter ch${num}`);
    }
    chapters.push(ch);
  }
  writeJson('chapters.json', chapters);
  return chapters.length;
}

// ============================================================================
// 2. Export & Enrich ChapterKnowledge (all 14 chapters) -> chapter_knowledge.json
// ============================================================================
const CHAPTER_ENRICHMENTS = {
  1: {
    mentalModel: {
      title: '程序即数学等式，求值即按需化简',
      analogy: '把 Haskell 程序想象成一张由纯公式构成的电子表格：单元格之间只有永恒依赖关系，没有“先改 A 再改 B”的时间线；只有当你真正查看某个格子时，它才按需算一次并永久缓存结果。',
      coreFormula: 'x = expr  ⇒  f(x) == f(expr)   （引用透明 · Call-by-Need）',
      whyItMatters: '摆脱“逐行修改内存状态”的命令式惯性后，你可以像化简代数方程一样重构、并行化并推理任何局部代码，而无需提心吊胆地追查隐式全局副作用。',
    },
    keyLaws: [
      {
        name: '引用透明 (Referential Transparency)',
        formula: 'let x = e in body  ≡  body[x := e]',
        meaning: '任意表达式皆可用其求值结果无损替换，且不改变程序任何外部可观察行为。',
      },
      {
        name: '惰性图归约共享 (Call-by-Need Sharing)',
        formula: 'let x = 2 + 3 in x * x  ⇒  (thunk 5) * (same 5)  ⇒  25',
        meaning: '同名局部绑定在堆上共享同一个 Thunk，首次求值至 WHNF 后原地覆写，绝不重复计算。',
      },
      {
        name: '表达式完备性 (Expression Completeness)',
        formula: 'if c then a else b :: T   (a :: T, b :: T)',
        meaning: 'Haskell 中没有无返回值的控制语句，条件分支必须永远产出同一静态类型的值。',
      },
    ],
    engineeringBridge: [
      {
        ecosystem: 'Swift / SwiftUI',
        concept: '值类型语义与声明式 View = f(State)',
        comparison: 'SwiftUI 将界面声明为状态的纯函数映射，正是引用透明思想在现代 UI 框架中的直接落地。',
      },
      {
        ecosystem: 'Rust',
        concept: '默认不可变绑定（let vs let mut）',
        comparison: 'Rust 借所有权限制可变别名，而 Haskell 更进一步从语言根基默认全面不可变并隔离副作用。',
      },
      {
        ecosystem: 'TypeScript / React',
        concept: '纯组件与 useMemo 记忆化',
        comparison: 'React 要求渲染函数保持纯粹无副作用；Haskell 在编译器层面把这种纯度推广至整个程序。',
      },
    ],
  },
  2: {
    mentalModel: {
      title: '列表是可按需展开的不可变单向流',
      analogy: '把 [a] 想象成一条装在惰性弹匣里的同型号车厢队列：头部 (:) 追加只需瞬间扣上一节新车厢并共享整条旧列车；而元组 (a, b) 则是栏位固定、每栏类型独立的精密仪表盘。',
      coreFormula: '[1, 2, 3]  ≡  1 : (2 : (3 : []))',
      whyItMatters: '看清列表的递归单链表本质与惰性构造特征，才能写出 O(1) 头插、支持无限区间 [1..] 消费且零越界崩溃的声明式数据处理代码。',
    },
    keyLaws: [
      {
        name: '列表构造等价 (Cons Desugaring)',
        formula: '[x1, x2, x3] == x1 : x2 : x3 : []',
        meaning: '方括号语法只是右结合中缀构造子 (:) 与空列表 [] 的语法糖。',
      },
      {
        name: '头插与尾接复杂度法则',
        formula: '(:) :: O(1)   vs   xs ++ ys :: O(length xs)',
        meaning: '(:) 仅分配 1 个节点并共享原列表尾部；(++) 必须完整复制左侧列表脊柱。',
      },
      {
        name: '列表推导式等价律',
        formula: '[f x | x <- xs, p x] == map f (filter p xs)',
        meaning: '声明式集合构建语法可直接翻译为过滤与映射管道，天然支持惰性流式消费。',
      },
    ],
    engineeringBridge: [
      {
        ecosystem: 'Python / Rust',
        concept: 'Generator 表达式与 Iterator 适配器',
        comparison: 'Python 的 (x*2 for x in count(1)) 与 Rust 的 (1..).map(|x| x*2).take(5) 都是 Haskell 惰性无限列表在主流语言中的对应物。',
      },
      {
        ecosystem: 'Swift',
        concept: 'Array vs Tuple 与 LazySequence',
        comparison: 'Swift 的元组同样是定长异构积类型；而数组 [T] 是连续内存，对应 Haskell 生产中的 Data.Vector 而非单链表 [a]。',
      },
    ],
  },
  3: {
    mentalModel: {
      title: '类型是编译期的形式化契约，Typeclass 是代数协议',
      analogy: '如果把函数比作精密齿轮，类型签名就是游标卡尺上的齿距规格，Hindley-Milner 类型推导自动检查所有啮合接口；而 Typeclass 就像“支持相等比较”或“可排序”的行业标准认证。',
      coreFormula: '值 (42)  ::  类型 (Int)  ::  种类 (*)',
      whyItMatters: '读懂多态类型签名与约束箭头 (=>) 后，往往只需看一眼函数签名就能推断出它的核心实现，甚至在编码前就让编译器排除整类逻辑错误。',
    },
    keyLaws: [
      {
        name: '参数多态免费定理 (Free Theorem)',
        formula: 'f :: a -> a  (且非发散)  ⇒  f ≡ id',
        meaning: '类型签名中的约束越少，函数能做的事越受限，从而换取越强的静态行为保证。',
      },
      {
        name: 'Eq 等价关系公理',
        formula: 'x == x  ∧  (x == y ⇔ y == x)  ∧  (x /= y ⇔ not (x == y))',
        meaning: '自定义 Eq 实例必须构成数学等价关系，否则去重、查表与集合运算会全面失真。',
      },
      {
        name: 'Kind 层级归约规则',
        formula: 'Either :: * -> * -> *  ⇒  Either String :: * -> *',
        meaning: '类型构造子像函数一样支持部分应用，这是写 Functor (Either e) 等高阶实例的前提。',
      },
    ],
    engineeringBridge: [
      {
        ecosystem: 'Swift',
        concept: 'Protocol 与 Associated Types',
        comparison: 'Swift 的 Equatable、Comparable、Hashable 协议直接对标 Haskell 的 Eq、Ord；但 Haskell 的 Typeclass 支持高阶类型（HKT）与按需孤儿外挂解耦。',
      },
      {
        ecosystem: 'Rust',
        concept: 'Trait 系统与单态化/词典传递',
        comparison: 'Rust 的 Trait 深受 Haskell Typeclass 启发：impl Ord for T 对应 instance Ord T，只是 Rust 默认编译期单态化而 GHC 结合词典传递与特化优化。',
      },
      {
        ecosystem: 'TypeScript',
        concept: '泛型约束与结构化类型',
        comparison: 'TypeScript 缺少内建高阶类型类自动派发，往往需要显式传入比较器或策略对象；Haskell 编译器会自动帮你传递 Typeclass 词典。',
      },
    ],
  },
  4: {
    mentalModel: {
      title: '按数据形状解构分支，让编译器检查完备性',
      analogy: '模式匹配就像海关的形状分拣模版：数据构造子从上到下依次落入对应的轮廓槽位并自动拆包绑定内部字段；守卫则是过检后的精细数值量尺。',
      coreFormula: 'f (x:xs) | p x = ...   （结构解构 + 布尔守卫）',
      whyItMatters: '用模式匹配替代层层嵌套的 if/null/索引下标访问，代码结构与数据构造定义完全同构，配合 -Wincomplete-patterns 彻底消灭漏判分支。',
    },
    keyLaws: [
      {
        name: '语法统一律 (Desugaring to Case)',
        formula: '函数多方程模式匹配  ≡  显式 case ... of 表达式',
        meaning: '函数头的模式匹配、let 绑定与 lambda 参数解构，最终在 GHC Core 中都统一归约为 case 表达式。',
      },
      {
        name: '表达式与作用域分工',
        formula: 'let ... in (任意位置表达式)   vs   where (跨守卫共享绑定)',
        meaning: 'where 附着于方程并跨全部守卫可见；let ... in 本身产出值，可嵌入任何子表达式。',
      },
      {
        name: 'As-Pattern 零重建共享',
        formula: 'all@(x:xs)  ⇒  all 直接复用原链表头指针',
        meaning: '同时拿到整体引用与拆包后的头尾绑定，避免匹配后重新分配 x:xs。',
      },
    ],
    engineeringBridge: [
      {
        ecosystem: 'Swift',
        concept: 'switch 完备模式匹配与 where 子句',
        comparison: 'Swift 的 switch case let .some(x) where x > 0 与 Haskell 的模式匹配加守卫几乎一一对应，均提供编译期穷尽性检查。',
      },
      {
        ecosystem: 'Rust',
        concept: 'match 表达式与 @ 绑定',
        comparison: 'Rust 的 match 同样是返回值表达式，且其 xs @ [first, ..] 语法直接承袭自 Haskell 的 as-pattern。',
      },
    ],
  },
  5: {
    mentalModel: {
      title: '用数学归纳法替代可变循环，用共递归生成无限流',
      analogy: '结构递归像一层层拆俄罗斯套娃直到最内层的空盒（基线条件）；共递归则像一台按需吐出票据的打印机，每扯下一张（模式匹配）才沿着构造子 (:) 惰性印出下一张。',
      coreFormula: 'P([]) ∧ (P(xs) ⇒ P(x:xs))   ⇔   结构递归正确性',
      whyItMatters: '不可变世界中没有 i++ 循环计数器；把问题拆成“基线情景 + 缩小后的同构子问题”，既是写函数的方法，也是证明函数正确的数学归纳步骤。',
    },
    keyLaws: [
      {
        name: '结构归纳终止条件',
        formula: '递归调用必须作用于严格更小的子结构（如 x:xs → xs）',
        meaning: '有限数据结构上每次剥离一层构造子，保证了函数必然到达基线条件并终止。',
      },
      {
        name: '受保护共递归 (Guarded Corecursion)',
        formula: 'fibs = 0 : 1 : zipWith (+) fibs (tail fibs)',
        meaning: '只要递归引用被非严格数据构造子 (:) 保护，无限结构就能按需一步步产出而不死循环。',
      },
      {
        name: '严格累加器规则',
        formula: 'go !acc (x:xs) = go (acc + x) xs   ⇒   O(1) 堆空间',
        meaning: '惰性尾递归若不强制累加器至 WHNF 会堆积 O(n) Thunk 链，必须加 ! 或使用 foldl\'。',
      },
    ],
    engineeringBridge: [
      {
        ecosystem: 'Swift / Rust',
        concept: 'while 循环状态机 vs 尾递归',
        comparison: '命令式循环本质上等价于带严格累加器的尾递归；Haskell 把状态显式化为函数参数，消除了循环体内的隐式变量修改。',
      },
      {
        ecosystem: 'Scala / Clojure',
        concept: '@tailrec 与 LazyList / lazy-seq',
        comparison: 'JVM 函数式语言需要显式标记尾递归与惰性序列构造器；Haskell 原生提供无限惰性流与 GHC Core 尾调用优化。',
      },
    ],
  },
  6: {
    mentalModel: {
      title: '函数是一等积木：柯里化拆解参数，fold 统摄所有循环',
      analogy: '把每个多参数函数看成一台可分步投币的自动贩卖机（柯里化）：先投第一个参数就吐出一台定制好的专属新机器；再用 (.) 把多台机器首尾焊成一条流式生产线。',
      coreFormula: 'foldr f z (x1 : x2 : [])  ==  x1 `f` (x2 `f` z)',
      whyItMatters: '90% 的手写递归本质上都是 map、filter、foldr 或 foldl\' 的特例；把遍历骨架抽成高阶组合子后，代码既浓缩为清晰管道，又让 GHC 能够自动做流融合优化。',
    },
    keyLaws: [
      {
        name: '右结合箭头与左结合应用',
        formula: 'a -> b -> c ≡ a -> (b -> c)   且   f x y ≡ (f x) y',
        meaning: '柯里化使部分应用无需任何额外语法糖，天然适配高阶函数参数槽位。',
      },
      {
        name: 'foldr 构造子替换律',
        formula: 'foldr (:) [] xs == xs',
        meaning: 'foldr 将列表中的每个 (:) 替换为 f、末尾 [] 替换为 z，因此天然支持短路与无限流产出。',
      },
      {
        name: '折叠选型黄金律',
        formula: '短路/构建惰性流 ⇒ foldr   |   归约单一严格值 ⇒ foldl\'',
        meaning: '选错折叠方向要么失去短路能力，要么在大数据上引发 foldl 的 O(n) Thunk 空间泄漏。',
      },
    ],
    engineeringBridge: [
      {
        ecosystem: 'Swift',
        concept: 'map / filter / reduce 与函数式链式调用',
        comparison: 'Swift 的 array.reduce(0, +) 对应 Haskell 严格左折叠 foldl\' (+) 0；但 Swift 默认急切求值，每次 .map 都会分配中间数组，除非改用 .lazy。',
      },
      {
        ecosystem: 'TypeScript / Ramda',
        concept: 'Array.prototype.reduce 与 pipe/compose',
        comparison: '前端函数式管道 pipe(filter, map, reduce) 直接源自 Haskell 的 (.) 复合与高阶组合子哲学。',
      },
      {
        ecosystem: 'Rust',
        concept: 'Iterator::fold / try_fold 与零成本融合',
        comparison: 'Rust 的迭代器链在编译期单态化消除中间分配，与 Haskell 借 Functor/foldr 融合定律达成异曲同工之妙。',
      },
    ],
  },
  7: {
    mentalModel: {
      title: '用限定命名空间隔离冲突，用精准容器替代通用列表',
      analogy: '模块系统就像精密实验室的试剂柜：用 import qualified 给每瓶试剂贴上清晰标签（M.lookup、T.pack），而不要把所有容器都倒进“列表”这一只大烧杯里。',
      coreFormula: 'import qualified Data.Map.Strict as M   （O(log n) 不可变平衡树）',
      whyItMatters: '列表 [a] 是绝佳的流式控制结构，但作为键值字典或长文本存储会退化为 O(n) 或内存膨胀；熟悉标准库容器分工是从“写玩具脚本”迈向“生产级 Haskell”的分水岭。',
    },
    keyLaws: [
      {
        name: '模块封装与不变量边界',
        formula: 'module Email (Email, mkEmail) where   （隐藏数据构造子）',
        meaning: '仅导出类型名与智能构造器，就能在模块边界用编译器强制守护领域不变量。',
      },
      {
        name: '生产容器复杂度选型律',
        formula: 'String/[] O(n)  →  Text/ByteString O(1)切片 · Map/Set O(log n) · Seq 两端O(1)',
        meaning: '依据访问模式选择不可变持久化数据结构，通过结构共享兼顾纯度与高性能。',
      },
    ],
    engineeringBridge: [
      {
        ecosystem: 'Swift / Rust',
        concept: '命名空间访问控制与 BTreeMap / String',
        comparison: 'Rust 的 BTreeMap 与 Haskell 的 Data.Map.Strict 同样保持键有序；而 Haskell 模块导出列表类似 Rust 的 pub 精细可见性控制。',
      },
      {
        ecosystem: 'Clojure / Scala',
        concept: '持久化不可变集合（Persistent HashMap / Vector）',
        comparison: '结构共享（Structural Sharing）使不可变 Map 插入新键只需复制 O(log n) 路径节点，无需深拷贝整棵树。',
      },
    ],
  },
  8: {
    mentalModel: {
      title: '用“和与积”的代数算术，把业务规则直接刻进类型里',
      analogy: '代数数据类型就像乐高精密模具：积类型（记录/元组）把必填字段捆成整体（乘法），和类型（枚举分支）把互斥状态严密隔开（加法），让非法组合在物理上根本拼不出来。',
      coreFormula: '|Either a b| = |a| + |b|     |(a, b)| = |a| × |b|',
      whyItMatters: '优秀的 Haskell 工程始于数据建模：先用 ADT 与 newtype 把非法状态变成“不可表示”，业务逻辑代码往往会自然缩减一半且零空指针异常。',
    },
    keyLaws: [
      {
        name: 'ADT 代数基数定律',
        formula: '|Maybe a| = 1 + |a|   ·   |(a, Either b c)| ≅ |Either (a,b) (a,c)|',
        meaning: '类型同构遵循小学代数分配律，帮助你识别冗余布尔标志并压缩非法状态空间。',
      },
      {
        name: 'type / newtype / data 三分律',
        formula: 'type (透明别名) · newtype (单构造单字段零开销) · data (通用和积类型)',
        meaning: '需要零运行时开销的语义隔离时永远首选 newtype（如 UserId、Sum、Product）。',
      },
      {
        name: 'Functor / Typeclass 实例一致性',
        formula: 'deriving (Eq, Ord, Show, Functor)   （编译器自动生成合法实例）',
        meaning: '优先利用 GHC deriving 机制生成标准类型类实例，减少手写样板并确保定律成立。',
      },
    ],
    engineeringBridge: [
      {
        ecosystem: 'Swift',
        concept: '带关联值的 enum + struct',
        comparison: 'Swift 的 enum Result<T, E> 与 indirect enum 二叉树直接源自 Haskell 的代数和类型（Sum Type）设计。',
      },
      {
        ecosystem: 'Rust',
        concept: 'enum + struct + #[derive(...)]',
        comparison: 'Rust 的 Option<T> / Result<T, E>、newtype 模式 struct UserId(u64) 与 #[derive] 几乎 1:1 复刻了本章核心概念。',
      },
      {
        ecosystem: 'TypeScript',
        concept: '可辨识联合类型（Discriminated Unions）',
        comparison: 'TS 需要手工加 kind: "paid" | "shipped" 标签字段模拟和类型；Haskell 原生内建零样板的构造子标签与穷尽模式匹配。',
      },
    ],
  },
  9: {
    mentalModel: {
      title: 'IO a 不是“执行副作用”，而是“一张纯函数拼装的行动蓝图”',
      analogy: '把 IO String 想象成一份烹饪菜谱而不是已经下锅炒熟的菜：你可以在纯函数世界里随意复制、传递、用 (>>=) 拼接两份菜谱，直到 main 交给 GHC 运行时厨师，副作用才在程序边界真正发生。',
      coreFormula: 'main :: IO ()   （纯核心 ⊂ 极薄 IO 壳）',
      whyItMatters: '彻底理解“描述副作用”与“执行副作用”的分离后，你会自然采用 Functional Core, Imperative Shell 架构：核心逻辑 100% 纯粹易测，外部交互被类型系统牢牢关在 IO 围栏内。',
    },
    keyLaws: [
      {
        name: 'IO 值的引用透明性',
        formula: 'let act = putStrLn "hi" in act >> act  （同一蓝图执行两次）',
        meaning: '创建 IO 值本身不触发任何外部动作；只有被串联进 main 并在运行时求值执行时才产生效果。',
      },
      {
        name: 'do 块去糖核心律',
        formula: 'do { x <- m; f x }  ≡  m >>= \\x -> f x',
        meaning: '<- 用于从 IO 蓝图中绑定未来执行结果，let 用于在纯世界命名普通表达式，二者泾渭分明。',
      },
      {
        name: '资源安全释放法则 (Bracket)',
        formula: 'withFile path mode action  ≡  bracket (openFile ...) hClose action',
        meaning: '惰性 IO 句柄容易泄露文件描述符，工程中必须用 withFile / bracket 确保异常安全关闭。',
      },
    ],
    engineeringBridge: [
      {
        ecosystem: 'TypeScript / Effect-TS',
        concept: 'Effect<A, E, R> 惰性描述 vs Promise 急切执行',
        comparison: 'JS 的 Promise 一经创建立刻开始执行（破坏引用透明）；Effect-TS 与 Scala ZIO / Cats Effect 均师法 Haskell IO 的惰性蓝图模型。',
      },
      {
        ecosystem: 'Swift',
        concept: 'async/await 与结构化并发边界',
        comparison: 'Swift 通过 async 标记隔离异步效应；Haskell 的 IO 类型隔离更为彻底——不仅隔离异步，还隔离一切磁盘、网络、随机数与可变引用。',
      },
    ],
  },
  10: {
    mentalModel: {
      title: '先定义干净的数据变换流水线，再用 fold 驱动状态演进',
      analogy: '面对复杂算法题（如逆波兰求值或最短路径规划），不要急着声明全局可变数组，而是把“每读入一个输入项，如何把旧摘要变成新摘要”写成一个纯步进函数，剩下的全部交给 foldl\'。',
      coreFormula: 'solve = extractResult . foldl\' step initialState . parseInput',
      whyItMatters: '这一章展示了真实问题如何被优雅地分解为“解析 → 不可变状态归约 → 结果提取”三段式纯管道，每一段都能独立推理和单独验证。',
    },
    keyLaws: [
      {
        name: '流式状态归约范式',
        formula: 'foldl\' :: (State -> Token -> State) -> State -> [Token] -> State',
        meaning: '逆波兰计算器栈与希思罗机场动态规划最优路径，本质上都是同一个高阶左折叠骨架。',
      },
      {
        name: '动态规划最优子结构递推',
        formula: 'dp(k) = transition(dp(k-1), section_k)',
        meaning: '只需保留前一步的不可变双路径对 (pathA, pathB)，即可在 O(n) 时间内线性推出全局最优解。',
      },
    ],
    engineeringBridge: [
      {
        ecosystem: 'Redux / TCA (Swift)',
        concept: 'Reducer: (State, Action) -> State',
        comparison: '前端 Redux 与 iOS The Composable Architecture 的 Reducer 签名，与本章逆波兰/路径规划的 foldl\' 步进函数完全同构。',
      },
      {
        ecosystem: 'Rust / 数据流引擎',
        concept: 'Scan / Fold 流式聚合管道',
        comparison: '把输入切分为 Token 流后用纯状态转换器折叠，使同一套业务算法无缝复用于批处理与实时流处理。',
      },
    ],
  },
  11: {
    mentalModel: {
      title: 'Functor 映射单盒，Applicative 协调多盒，Monoid 折叠聚合',
      analogy: '想象三套升级装备：Functor (fmap) 能把手伸进一个加密盒子里改造里面的物品而不拆盒；Applicative (<*>) 能让装在盒子里的函数与装在盒子里的参数隔空配对；Monoid (<>, mempty) 则定义了任意多个同类结果的无损合并法则。',
      coreFormula: 'fmap :: (a->b) -> f a -> f b   ·   (<*>) :: f (a->b) -> f a -> f b',
      whyItMatters: 'Functor、Applicative 与 Monoid 构成 Haskell 代数抽象的黄金三角：它们比 Monad 更轻量、更易组合与并行化，是解析器、表单多错误校验、Foldable 与 Traversable 的直接基石。',
    },
    keyLaws: [
      {
        name: 'Functor 融合律 (Composition Law)',
        formula: 'fmap f . fmap g == fmap (f . g)',
        meaning: '连续两次映射可安全融合为单次遍历，消除中间容器分配而不改变任何结果。',
      },
      {
        name: 'Applicative 同态与交换律',
        formula: 'pure f <*> pure x == pure (f x)   ·   f <$> u <*> v == liftA2 f u v',
        meaning: 'pure 仅打包纯值不引入额外效应，独立上下文参数可静态分析与并行组合。',
      },
      {
        name: 'Monoid 结合律与单位元',
        formula: '(x <> y) <> z == x <> (y <> z)   ·   mempty <> x == x == x <> mempty',
        meaning: '结合律允许任意切分任务做并行归约（MapReduce），单位元保证空输入总有安全默认值。',
      },
    ],
    engineeringBridge: [
      {
        ecosystem: 'Swift',
        concept: 'Optional.map / Result.map 与 zip 组合',
        comparison: 'Swift 的 Optional.map、Array.map 与 Combine Publisher.map 都是 Functor 的具体实例，只是缺少统一的高阶类型类把它们抽象成同一个 fmap。',
      },
      {
        ecosystem: 'Rust',
        concept: 'Option::map / Result::and / Iterator::fold',
        comparison: 'Rust 的 Option/Result map 对标 Functor，而表单并发校验库则借用了 Applicative Validation 收集全部错误的模式。',
      },
      {
        ecosystem: '分布式系统 / MapReduce',
        concept: '可并行分治归约（Monoid Aggregation）',
        comparison: 'Spark / Flink 的分布式聚合要求合并算子满足结合律与单位元——这正是 Haskell 的 Monoid 公理！',
      },
    ],
  },
  12: {
    mentalModel: {
      title: 'Monad = 带上下文的流水线胶水，允许下一步依赖上一步的值',
      analogy: '如果 Applicative 是一张出发前就画死的静态流水线，那么 Monad (>>=) 就是带条件分叉的智能轨道：每一站拆开上一个盒子里的结果，现场决定下一站要走进哪个新盒子，最后用 join 自动抚平双层嵌套。',
      coreFormula: 'm >>= f  ≡  join (fmap f m)',
      whyItMatters: 'Maybe 的空值短路、Either 的错误传播、列表的非确定性搜索与 IO 的顺序执行，全都被统一在 (>>=) 与 do 语法这一套极简接口之下，学会一次即可通吃整个生态。',
    },
    keyLaws: [
      {
        name: 'Monad 左/右单位律',
        formula: 'return a >>= k == k a    ∧    m >>= return == m',
        meaning: 'return 只是把纯值无副作用地装进上下文，在 bind 链头尾加减 return 绝不改变语义。',
      },
      {
        name: 'Monad 结合律 (Associativity)',
        formula: '(m >>= k) >>= h == m >>= (\\x -> k x >>= h)',
        meaning: '等价于 Kleisli 复合 (f >=> g) >=> h == f >=> (g >=> h)，保证 do 代码块可以像普通函数一样自由抽取重构。',
      },
      {
        name: 'do 语法等价转换律',
        formula: 'do { x <- a; y <- b x; pure (x, y) }  ≡  a >>= \\x -> b x >>= \\y -> pure (x, y)',
        meaning: 'do 并不是魔法命令式模式，而纯粹是编译器按机械规则去糖成的嵌套 (>>=) 表达式。',
      },
    ],
    engineeringBridge: [
      {
        ecosystem: 'Swift',
        concept: 'Optional.flatMap / Result.flatMap 与 try 链',
        comparison: 'Swift 中的 flatMap 就是 Haskell 的 flip (>>=)；而 Swift 的 throws / try 错误早退链本质上就是 Either Error Monad 的专用语法糖。',
      },
      {
        ecosystem: 'Rust',
        concept: 'Option/Result::and_then 与 ? 运算符',
        comparison: 'Rust 的 ? 运算符相当于针对 Option/Result 特化的单子 do 语法糖，遇 None/Err 自动短路返回。',
      },
      {
        ecosystem: 'TypeScript',
        concept: 'Promise.then / async-await 与 Array.flatMap',
        comparison: 'async/await 如同特化版的 do 语法，而 Array.prototype.flatMap 则是 List Monad 的 (>>=) 映射与展平。',
      },
    ],
  },
  13: {
    mentalModel: {
      title: 'RWS 三剑客（只读、只写、状态）+ 变换器栈把纯计算武装到生产',
      analogy: 'Reader 是全链路只读广播（配置注入），Writer 是沿途自动盖章的审计账本（日志收集），State 是隐式接力传递的不可变接力棒（纯状态机）；而 Monad Transformer 则是把这几种能力自由叠装的模块化插槽。',
      coreFormula: 'Reader r a ≅ r -> a  ·  Writer w a ≅ (a, w)  ·  State s a ≅ s -> (a, s)',
      whyItMatters: '真实工程从不只用一种效应：理解 Reader/Writer/State 的纯函数本质、变换器堆叠顺序以及 mtl 能力约束（MonadReader/MonadState/MonadIO），就打通了构建大型 Haskell 后端服务的任督二脉。',
    },
    keyLaws: [
      {
        name: 'Reader / State 绑定展开律',
        formula: '(f >>= k) r = k (f r) r   ·   runState (m >>= k) s = let (a, s1) = runState m s in runState (k a) s1',
        meaning: '揭开语法糖后，Reader 只是共享同一入参 r，State 只是把新状态 s1 穿线传给下一阶段。',
      },
      {
        name: 'MonadTrans 提升同态律',
        formula: 'lift . return == return   ∧   lift (m >>= f) == lift m >>= (lift . f)',
        meaning: '把内层效应提升进外层变换器栈必须完整保持内层 Monad 结构，不偷加额外副作用。',
      },
      {
        name: '变换器堆叠非交换律',
        formula: 'StateT s (Either e) a  (遇错回滚)   ≠   ExceptT e (State s) a  (遇错保留状态)',
        meaning: '外层决定状态何时被包裹或抛弃；选对内外顺序直接决定事务回滚语义。',
      },
    ],
    engineeringBridge: [
      {
        ecosystem: 'Swift / SwiftUI',
        concept: '@Environment 依赖注入与 @State 状态流',
        comparison: 'SwiftUI 的 @Environment 向下传播只读上下文对应 Reader，而局部覆写 .environment(...) 精准对标 Reader 的 local！',
      },
      {
        ecosystem: 'React / TypeScript',
        concept: 'Context Provider 与不可变 Reducer',
        comparison: 'React Context 避免逐层透传 props（prop drilling），与 Reader Monad 解决“全局配置参数污染”的动机如出一辙。',
      },
      {
        ecosystem: '生产后端架构',
        concept: 'ReaderT Env IO 设计模式',
        comparison: '现代 Haskell 生产服务（如 Servant/Yesod 后端）广泛以 ReaderT Env IO 为主干，配合 STM TVar 兼顾并发性能与类型清晰。',
      },
    ],
  },
  14: {
    mentalModel: {
      title: 'Zipper 把树从“焦点”拎起来，用面包屑栈实现 O(1) 不可变局部修改',
      analogy: '修改一棵不可变二叉树的深层叶子，不必每次从树根重写整条路径：就像拉拉链一样，把焦点停在当前子树，把沿途经过的父节点与未进入的兄弟子树折叠进手边的“面包屑栈”，改完再原路拉合，未触及的子树 100% 零拷贝共享。',
      coreFormula: 'Zipper a  =  (Focus Tree a, [Crumb a])   ≅   ∂(Tree a) × a',
      whyItMatters: 'Zipper 不仅解决了不可变树/文本编辑器光标的 O(1) 局部导航与编辑难题，更在数学上揭示了数据结构“求导（One-Hole Context）”以及 Comonad / Lens 光学抽象的深刻联系。',
    },
    keyLaws: [
      {
        name: '焦点回溯互逆律',
        formula: 'goLeft z >>= goUp == Just z   （当左子树存在时）',
        meaning: '压入 LeftCrumb 后再弹出重建父节点，与原树结构完全一致且未修改分支严格指针共享。',
      },
      {
        name: '局部 O(1) 修改与结构共享',
        formula: 'modify f (Node x l r, bs) = (Node (f x) l r, bs)   （O(1) 分配 1 个节点）',
        meaning: '无论树有多深，焦点处更新只新分配单个节点，其余全部子树与面包屑原样共享。',
      },
      {
        name: 'Zipper 与 Comonad 对偶直觉',
        formula: 'extract :: Zipper a -> a   ·   duplicate :: Zipper a -> Zipper (Zipper a)',
        meaning: '带非空焦点的 Zipper 天然构成 Comonad：随时可 extract 当前焦点，亦可基于邻域上下文做局部演化。',
      },
    ],
    engineeringBridge: [
      {
        ecosystem: '现代文本编辑器 / IDE',
        concept: 'Gap Buffer / Rope 光标与不可变撤销栈',
        comparison: '编辑器在光标处高频局部插入删除、同时 O(1) 保存历史快照以支持无限 Undo/Redo，正是 Zipper 不可变结构共享的经典战场。',
      },
      {
        ecosystem: 'XMonad / 窗口管理器',
        concept: 'StackSet 聚焦工作区导航',
        comparison: '著名 Haskell 平铺窗口管理器 XMonad 直接使用非空列表 Zipper 管理当前焦点窗口与左右窗口栈，并在 QuickCheck 下形式化验证不变量。',
      },
    ],
  },
};

function exportChapterKnowledge() {
  const mod = loadTsDataModule('src/data/chapterKnowledge.ts');
  const map = mod.CHAPTER_KNOWLEDGE;
  const list = Object.keys(map)
    .map((k) => Number(k))
    .sort((a, b) => a - b)
    .map((id) => {
      const item = structuredClone(map[id]);
      // Remove legacy H-99 linkage completely
      delete item.relatedH99;

      // Cross-link enriched reduction scenarios & typeclasses cleanly
      const addRed = (rid) => {
        if (!item.relatedReductionIds.includes(rid)) item.relatedReductionIds.push(rid);
      };
      const addTc = (tid) => {
        if (!item.relatedTypeclassIds.includes(tid)) item.relatedTypeclassIds.push(tid);
      };

      if (id === 11) {
        addRed('applicative-validation');
        addRed('functor-fusion');
      }
      if (id === 13) {
        addRed('state-monad-threading');
        addRed('writer-monad-logging');
        addRed('reader-env-injection');
        addTc('MonadTrans');
        addTc('MonadIO');
        addTc('MonadReader');
        addTc('MonadState');
      }
      if (id === 14) {
        addRed('lens-focus-update');
        addTc('Comonad');
      }

      const extra = CHAPTER_ENRICHMENTS[id];
      if (!extra) throw new Error(`Missing CHAPTER_ENRICHMENTS for chapter ${id}`);

      return {
        ...item,
        mentalModel: extra.mentalModel,
        keyLaws: extra.keyLaws,
        engineeringBridge: extra.engineeringBridge,
      };
    });
  writeJson('chapter_knowledge.json', list);
  return list.length;
}

// ============================================================================
// 3. Export + Enrich Reduction Scenarios (6 base + 6 new = 12) -> reduction_scenarios.json
// ============================================================================
const NEW_REDUCTION_SCENARIOS = [
  {
    id: 'state-monad-threading',
    num: '07',
    title: 'State Monad 状态线程展开',
    shortTitle: 'State 状态线程',
    enTitle: 'State Monad Threading & runState',
    tagline:
      '看似可变的局部状态，本质是纯函数 s -> (a, s) 经由 (>>=) 隐式穿针引线；runState 在最外层一次性传入初始状态触发整条转换链。',
    relatedChapterId: 13,
    relatedChapterLabel: '第 13 章 · 再来看看更多 Monad',
    variants: [
      {
        id: 'stack-push-pop',
        label: '栈状态穿线 · runState (push 3 >> pop) [1, 2]',
        shortLabel: '栈 push / pop 穿线',
        expression: 'runState (push 3 >> pop) [1, 2]',
        summary:
          '完整展开 State 的 (>>=) 组合子：先将初始栈 [1, 2] 传入 push 3 得到新栈 [3, 1, 2]，再自动将新栈喂给 pop 弹出栈顶 3，全程无任何原地可变写入。',
        ghciCode: 'runState (push 3 >> pop) [1, 2]',
        ghciLabel: 'State Monad · 栈状态穿线求值',
        relatedChapterId: 13,
        steps: [
          {
            before: 'runState (',
            redex: 'push 3 >> pop',
            after: ') [1, 2]',
            rule: '语法去糖 Desugar',
            ruleKind: 'desugar',
            explanation:
              '顺序丢弃运算符 (>>) 定义为 m >> n = m >>= \\_ -> n。因为 push 3 只产生占位结果 ()，后续 pop 忽略该值，只关心被更新后的栈状态。',
            heapNote: '定义：push x = State (\\s -> ((), x:s))；pop = State (\\(x:xs) -> (x, xs))',
          },
          {
            before: '',
            redex: 'runState (push 3 >>= \\_ -> pop) [1, 2]',
            after: '',
            rule: '定律展开 State (>>=)',
            ruleKind: 'law',
            explanation:
              '按 State 的 Monad 实例展开：runState (m >>= f) s0 = let (a, s1) = runState m s0 in runState (f a) s1。初始栈 [1, 2] 被送入第一阶段 push 3。',
            heapNote: '状态线 s0 = [1, 2] 进入第一阶段计算',
          },
          {
            before: 'let (a, s1) = ',
            redex: 'runState (push 3) [1, 2]',
            after: ' in runState ((\\_ -> pop) a) s1',
            rule: 'β-代换 Substitution',
            ruleKind: 'beta',
            explanation:
              '拆开 push 3 内部包裹的纯函数 \\s -> ((), 3:s) 并应用到 [1, 2]，生成新元组 ((), [3, 1, 2])。旧列表 [1, 2] 通过不可变结构共享作为新列表尾部。',
            heapNote: '产出：a = ()，新状态 s1 = 3 : [1, 2] = [3, 1, 2]',
          },
          {
            before: 'runState (',
            redex: '(\\_ -> pop) ()',
            after: ') [3, 1, 2]',
            rule: 'β-代换 Substitution',
            ruleKind: 'beta',
            explanation:
              '将 let 绑定的结果 a = () 与新状态 s1 = [3, 1, 2] 代入后续分支。匿名函数 (\\_ -> pop) 丢弃 ()，得到待执行的动作 pop。',
            heapNote: '状态线 s1 = [3, 1, 2] 隐式传递给 pop',
          },
          {
            before: '',
            redex: '(\\(x:xs) -> (x, xs)) [3, 1, 2]',
            after: '',
            rule: '模式匹配 Pattern Match',
            ruleKind: 'pattern',
            explanation:
              'runState 拆开 pop 内部函数并对 [3, 1, 2] 执行列表构造子 (x:xs) 模式匹配：绑定栈顶 x = 3，剩余栈 xs = [1, 2]。',
            heapNote: '匹配成功：x ↦ 3，xs ↦ [1, 2]（共享原链表尾节点）',
          },
          {
            before: '',
            redex: '(3, [1, 2])',
            after: '',
            rule: '归约完成 Normal Form',
            ruleKind: 'share',
            explanation:
              '得到最终二元组 (3, [1, 2])：左分量是弹出值 3，右分量是最终栈状态 [1, 2]。整条链完全由纯函数组合而成，无任何副作用或可变内存。',
            heapNote: '最终范式：(返回值 3, 终态 [1, 2])',
          },
        ],
      },
      {
        id: 'modify-gets-counter',
        label: '状态修改与投影 · runState (modify (*2) >> gets (+1)) 5',
        shortLabel: 'modify / gets 计数器',
        expression: 'runState (modify (*2) >> gets (+1)) 5',
        summary:
          '演示 mtl 风格最常用的两个基础组合子：modify f 原地变换状态而不产出有意义的值，gets g 读取当前状态并做纯投影而不改变状态。',
        ghciCode: 'runState (modify (*2) >> gets (+1)) 5',
        ghciLabel: 'State Monad · modify 与 gets 组合',
        relatedChapterId: 13,
        steps: [
          {
            before: 'runState (',
            redex: 'modify (*2) >> gets (+1)',
            after: ') 5',
            rule: '语法去糖 Desugar',
            ruleKind: 'desugar',
            explanation:
              '先将 (>>) 去糖为 modify (*2) >>= \\_ -> gets (+1)。注意 modify f = State (\\s -> ((), f s))，gets g = State (\\s -> (g s, s))。',
            heapNote: '构造纯状态转换描述，初始状态 5 尚未注入',
          },
          {
            before: 'let (_, s1) = ',
            redex: '(\\s -> ((), s * 2)) 5',
            after: ' in runState (gets (+1)) s1',
            rule: 'β-代换 Substitution',
            ruleKind: 'beta',
            explanation:
              'runState 注入初始状态 s0 = 5，触发第一阶段 modify (*2) 的状态函数。此时 s * 2 在惰性状态下形成 Thunk，等待后续消费或强制求值。',
            heapNote: '堆绑定：s1 ↦ THUNK(5 * 2)',
          },
          {
            before: 'let (_, s1) = ((), ',
            redex: '5 * 2',
            after: ') in runState (gets (+1)) s1',
            rule: 'WHNF 强制求值',
            ruleKind: 'whnf',
            explanation:
              '乘法归约 5 * 2 ⇒ 10（WHNF）。第一阶段完成，得到状态对 ((), 10)，新状态 s1 = 10 被穿线传递给第二阶段。',
            heapNote: '状态演进：s0 = 5 → s1 = 10',
          },
          {
            before: '',
            redex: 'runState (gets (+1)) 10',
            after: '',
            rule: 'β-代换 Substitution',
            ruleKind: 'beta',
            explanation:
              '展开 gets (+1) = State (\\s -> (s + 1, s)) 并传入状态 10。gets 的语义关键是：只对返回值应用 (+1)，而状态槽位原样保留 10。',
            heapNote: '形成表达式：(10 + 1, 10)',
          },
          {
            before: '(',
            redex: '10 + 1',
            after: ', 10)',
            rule: 'WHNF 强制求值',
            ruleKind: 'whnf',
            explanation:
              '对返回值槽位中的算术 redex 10 + 1 强制求值，得到 11；右侧状态槽位保持 10 不变。',
            heapNote: '投影计算：10 + 1 ⇒ 11 · 状态保持 10',
          },
          {
            before: '',
            redex: '(11, 10)',
            after: '',
            rule: '归约完成 Normal Form',
            ruleKind: 'share',
            explanation:
              '最终结果为 (11, 10)：返回值 11 反映了经过 (+1) 投影的结果，而持久状态停留在 modify (*2) 后的 10。',
            heapNote: '最终范式：(返回值 11, 终态 10)',
          },
        ],
      },
    ],
  },
  {
    id: 'applicative-validation',
    num: '08',
    title: 'Applicative 并行校验 vs Monad 短路',
    shortTitle: 'Applicative 并行校验',
    enTitle: 'Applicative Validation vs Monadic Short-Circuit',
    tagline:
      'Monad (>>=) 因后续步骤依赖前值而必然在首个错误处短路；Applicative (<*>) 各分支彼此独立，配合 Semigroup 可一次性收集全部表单校验错误。',
    relatedChapterId: 11,
    relatedChapterLabel: '第 11 章 · Functors、Applicative Functors 与 Monoids',
    variants: [
      {
        id: 'either-short-circuit',
        label: 'Monad 短路 · Either 链遇错即停',
        shortLabel: 'Either Monad 短路',
        expression: 'Left ["邮箱无效"] >>= \\e -> Left ["密码过短"] >>= \\p -> Right (e, p)',
        summary:
          '当用 Either Monad 串联多个字段校验时，第一项返回 Left 后 (>>=) 立刻短路，第二个校验动作根本没有机会运行，用户一次只能看到第一条错误。',
        ghciCode: 'Left ["邮箱无效"] >>= (\\e -> Left ["密码过短"] >>= (\\p -> Right (e, p)))',
        ghciLabel: 'Either Monad · 首个 Left 即短路',
        relatedChapterId: 11,
        steps: [
          {
            before: '',
            redex: 'Left ["邮箱无效"] >>= (\\e -> ...)',
            after: '',
            rule: '模式匹配 Either (>>=)',
            ruleKind: 'pattern',
            explanation:
              '查阅 Either 的 Monad 实例：Left err >>= _ = Left err；Right x >>= f = f x。此处左操作数外层构造子匹配 Left ["邮箱无效"]。',
            heapNote: '待匹配构造子：Left ["邮箱无效"]',
          },
          {
            before: '',
            redex: 'Left err >>= _',
            after: '  ⇒  Left err',
            rule: '短路求值 Short-Circuit',
            ruleKind: 'shortcircuit',
            explanation:
              '因为右支回调 (\\e -> ...) 依赖左支解包出的值 e，在缺乏有效 e 的情况下无法调用后续函数，Either Monad 只能立即放弃右侧整棵子树。',
            heapNote: '右侧密码校验 Thunk 从未进入求值，直接被丢弃',
          },
          {
            before: '丢弃未求值分支：',
            redex: 'Left ["密码过短"]',
            after: ' 永远不会执行',
            rule: 'Thunk 延迟',
            ruleKind: 'thunk',
            explanation:
              '这是 Monad 顺序依赖的固有代价：由于 (>>=) 允许后一步根据前一步的值动态改变控制流，类型系统无法在不拿到 e 的前提下安全执行后续校验。',
            heapNote: '密码校验错误被静默掩盖，用户需二次提交才能发现',
          },
          {
            before: '直接返回首个错误：',
            redex: 'Left ["邮箱无效"]',
            after: '',
            rule: 'WHNF 强制求值',
            ruleKind: 'whnf',
            explanation:
              '表达式已经到达外层构造子 Left 的弱头范式，无需触碰任何剩余绑定，直接向上层调用者传播错误。',
            heapNote: '短路路径：总归约步数 O(1)',
          },
          {
            before: '',
            redex: 'Left ["邮箱无效"]',
            after: '',
            rule: '归约完成 Normal Form',
            ruleKind: 'share',
            explanation:
              '最终只捕获了 ["邮箱无效"]。如果业务需要“依赖前一步结果的顺序流程”（如查库后再发邮件），短路是优点；但对表单独立字段校验则是体验缺陷。',
            heapNote: '最终范式：Left ["邮箱无效"]（仅 1 条错误）',
          },
        ],
      },
      {
        id: 'validation-accumulate',
        label: 'Applicative 聚合 · Validation 错误累积',
        shortLabel: 'Validation 错误聚合',
        expression: '(,) <$> Failure ["邮箱无效"] <*> Failure ["密码过短"]',
        summary:
          '借助同构于 Either 但专为 Applicative 设计的 Validation e a，(<*>) 在左右皆为 Failure 时利用 Semigroup (<>) 合并全部错误，展示 Applicative 相比 Monad 的静态并行优势。',
        ghciCode: '(,) <$> Failure ["邮箱无效"] <*> Failure ["密码过短"]',
        ghciLabel: 'Applicative Validation · 错误累加',
        relatedChapterId: 11,
        steps: [
          {
            before: '(',
            redex: '(,) <$> Failure ["邮箱无效"]',
            after: ') <*> Failure ["密码过短"]',
            rule: '左结合分组',
            ruleKind: 'desugar',
            explanation:
              '(<$>) 与 (<*>) 均为 infixl 4（同优先级左结合），表达式先对左侧执行 Functor 映射 fmap (,) (Failure ["邮箱无效"])。',
            heapNote: '结构独立：左右两个表单字段校验互不依赖对方的值',
          },
          {
            before: '',
            redex: 'fmap (,) (Failure ["邮箱无效"])',
            after: ' <*> Failure ["密码过短"]',
            rule: '模式匹配 Functor',
            ruleKind: 'pattern',
            explanation:
              '按 Validation 的 Functor 实例：fmap _ (Failure e) = Failure e。因为没有成功值可包装，直接原样保留 Failure ["邮箱无效"]。',
            heapNote: '左侧归约为 Failure ["邮箱无效"] :: Validation [String] (b -> (a, b))',
          },
          {
            before: '',
            redex: 'Failure ["邮箱无效"] <*> Failure ["密码过短"]',
            after: '',
            rule: '模式匹配 Applicative (<*>)',
            ruleKind: 'pattern',
            explanation:
              '关键分水岭！与 Either 的 (<*>) 必须与 (>>=) 保持一致从而短路不同，Validation 不提供 Monad 实例，其 (<*>) 专门检查两端是否同为 Failure。',
            heapNote: '进入分支：Semigroup e => Failure e1 <*> Failure e2 = Failure (e1 <> e2)',
          },
          {
            before: 'Failure (',
            redex: '["邮箱无效"] <> ["密码过短"]',
            after: ')',
            rule: '定律展开 Semigroup (<>)',
            ruleKind: 'law',
            explanation:
              '调用错误容器 [String] 的 Semigroup 实例（列表拼接 ++），将两个独立校验失败原因无损合并为一个完整错误列表。',
            heapNote: '合并运算：["邮箱无效"] ++ ["密码过短"]',
          },
          {
            before: 'Failure ',
            redex: '["邮箱无效", "密码过短"]',
            after: '',
            rule: 'WHNF 强制求值',
            ruleKind: 'whnf',
            explanation:
              '列表拼接完成，构造出聚合后的 Failure 节点。注意正因为 Validation 故意拒绝实现 Monad，它才合法地打破了短路限制。',
            heapNote: '聚合错误数：2 条 · 零信息丢失',
          },
          {
            before: '',
            redex: 'Failure ["邮箱无效", "密码过短"]',
            after: '',
            rule: '归约完成 Normal Form',
            ruleKind: 'share',
            explanation:
              '一次校验收集全部字段错误！这是 Haskell 中“最少权力原则（Principle of Least Power）”的经典范例：只需要独立组合时选 Applicative 而非 Monad。',
            heapNote: '最终范式：Failure ["邮箱无效", "密码过短"]',
          },
        ],
      },
    ],
  },
  {
    id: 'writer-monad-logging',
    num: '09',
    title: 'Writer Monad 日志累积与 Monoid 结合律',
    shortTitle: 'Writer 日志累积',
    enTitle: 'Writer [String] a Logging & Monoid Associativity',
    tagline:
      'Writer w a 将“返回值 + 审计日志”封装为纯二元组 (a, w)，每步 (>>=) 自动以 Monoid (<>) 合并日志；listen 与 censor 更支持无副作用的局部日志拦截与改写。',
    relatedChapterId: 13,
    relatedChapterLabel: '第 13 章 · 再来看看更多 Monad',
    variants: [
      {
        id: 'writer-tell-chain',
        label: 'tell 串联 · runWriter (tell ["A"] >> tell ["B"] >> pure 42)',
        shortLabel: 'tell 串联累积',
        expression: 'runWriter (tell ["A"] >> tell ["B"] >> pure 42)',
        summary:
          '展示 Writer [String] Int 如何把两段 tell 日志与最终纯值 42 经由 (>>=) 自动拼合：pure 产生 mempty = []，每一步 bind 用 (<>) 无缝衔接日志流。',
        ghciCode: 'runWriter (tell ["A"] >> tell ["B"] >> pure 42)',
        ghciLabel: 'Writer Monad · tell 串联与 Monoid 合并',
        relatedChapterId: 13,
        steps: [
          {
            before: 'runWriter (',
            redex: 'tell ["A"] >> (tell ["B"] >> pure 42)',
            after: ')',
            rule: '语法去糖 Desugar',
            ruleKind: 'desugar',
            explanation:
              '将顺序运算符 (>>) 展开为 (>>= \\_ -> ...)。回想定义：tell w = Writer ((), w)，pure x = Writer (x, mempty)。',
            heapNote: '基础原语：tell ["A"] = Writer ((), ["A"])，pure 42 = Writer (42, [])',
          },
          {
            before: 'let ((), w1) = ',
            redex: 'runWriter (tell ["A"])',
            after: ' in let (res, w2) = runWriter (tell ["B"] >> pure 42) in (res, w1 <> w2)',
            rule: '定律展开 Writer (>>=)',
            ruleKind: 'law',
            explanation:
              '按 Writer 的 Monad 实例展开：Writer (a, w1) >>= k = let (b, w2) = runWriter (k a) in Writer (b, w1 <> w2)。提取首段日志 w1 = ["A"]。',
            heapNote: '已收集第一段日志：w1 = ["A"]',
          },
          {
            before: 'let (res, w2) = ',
            redex: 'runWriter (tell ["B"] >>= \\_ -> pure 42)',
            after: ' in (res, ["A"] <> w2)',
            rule: '定律展开 Writer (>>=)',
            ruleKind: 'law',
            explanation:
              '继续展开内层 bind：tell ["B"] 产出 ((), ["B"])，接着调用 pure 42 产出 (42, mempty) 即 (42, [])。',
            heapNote: '内层两段日志：["B"] 与 mempty = []',
          },
          {
            before: '(42, ["A"] <> (',
            redex: '["B"] <> []',
            after: '))',
            rule: 'Monoid 右单位律',
            ruleKind: 'law',
            explanation:
              '依据 Monoid 右单位元定律 x <> mempty == x，["B"] <> [] 直接化简为 ["B"]，pure 42 不会注入任何多余日志条目。',
            heapNote: '化简内层日志：["B"] <> [] ⇒ ["B"]',
          },
          {
            before: '(42, ',
            redex: '["A"] <> ["B"]',
            after: ')',
            rule: 'WHNF 强制求值',
            ruleKind: 'whnf',
            explanation:
              '对列表 Semigroup 实例 (<>)（即 ++）执行归约，将两段日志按时间顺序合并为 ["A", "B"]。注意右结合合并避免了左结合的 O(n²) 陷阱。',
            heapNote: '右结合拼接：["A"] ++ ["B"] ⇒ ["A", "B"]',
          },
          {
            before: '',
            redex: '(42, ["A", "B"])',
            after: '',
            rule: '归约完成 Normal Form',
            ruleKind: 'share',
            explanation:
              '最终产出纯二元组 (42, ["A", "B"])：业务计算结果与完整审计日志分离且无任何全局变量或 IO 副作用。',
            heapNote: '最终范式：(结果 42, 累积日志 ["A", "B"])',
          },
        ],
      },
      {
        id: 'writer-listen-censor',
        label: 'listen / censor 拦截 · runWriter (censor (map ("# " ++)) (listen (tell ["ok"] >> pure 7)))',
        shortLabel: 'listen / censor 拦截',
        expression: 'runWriter (censor (map ("# " ++)) (listen (tell ["ok"] >> pure 7)))',
        summary:
          '演示 Writer 进阶组合子：listen 把子计算产生的日志暴露给返回值槽位供审计检查，censor 在日志离开作用域前对整段日志施加纯函数过滤或加前缀。',
        ghciCode: 'runWriter (censor (map ("# " ++)) (listen (tell ["ok"] >> pure 7)))',
        ghciLabel: 'Writer Monad · listen 窥探与 censor 改写',
        relatedChapterId: 13,
        steps: [
          {
            before: 'runWriter (censor (map ("# " ++)) (listen (',
            redex: 'tell ["ok"] >> pure 7',
            after: ')))',
            rule: '定律展开 Writer (>>=)',
            ruleKind: 'law',
            explanation:
              '最内层子计算先归约：tell ["ok"] 记录日志 ["ok"]，接 pure 7 返回值 7 与空日志 []，合并得到 Writer (7, ["ok"])。',
            heapNote: '子计算产出：(7, ["ok"])',
          },
          {
            before: 'runWriter (censor (map ("# " ++)) (',
            redex: 'listen (Writer (7, ["ok"]))',
            after: '))',
            rule: '定律展开 listen',
            ruleKind: 'law',
            explanation:
              'listen 的定义是 listen (Writer (a, w)) = Writer ((a, w), w)：把子计算日志 w 复制一份放进返回值元组，同时保持外层日志流完整。',
            heapNote: 'listen 复制日志到返回值：((7, ["ok"]), ["ok"])',
          },
          {
            before: 'runWriter (',
            redex: 'censor (map ("# " ++)) (Writer ((7, ["ok"]), ["ok"]))',
            after: ')',
            rule: '定律展开 censor',
            ruleKind: 'law',
            explanation:
              'censor f (Writer (a, w)) = Writer (a, f w)：仅对日志槽位 w 施加变换函数 f，完全不改动返回值槽位 a = (7, ["ok"])。',
            heapNote: '区分槽位：返回值 (7, ["ok"]) 保持原样，日志槽进入 map ("# " ++)',
          },
          {
            before: '((7, ["ok"]), ',
            redex: 'map ("# " ++) ["ok"]',
            after: ')',
            rule: 'β-代换 Substitution',
            ruleKind: 'beta',
            explanation:
              '将前缀函数 ("# " ++) 映射至日志列表中的每条消息，构造 ["# " ++ "ok"]。',
            heapNote: '改写审计日志：["ok"] → ["# ok"]',
          },
          {
            before: '((7, ["ok"]), [',
            redex: '"# " ++ "ok"',
            after: '])',
            rule: 'WHNF 强制求值',
            ruleKind: 'whnf',
            explanation:
              '字符串拼接归约为 "# ok"，日志列表达到完全范式 ["# ok"]。',
            heapNote: '日志槽就绪：["# ok"]',
          },
          {
            before: '',
            redex: '((7, ["ok"]), ["# ok"])',
            after: '',
            rule: '归约完成 Normal Form',
            ruleKind: 'share',
            explanation:
              '最终结果清晰展示 listen 与 censor 的正交性：返回值保留了内部截获的原始快照 (7, ["ok"])，而对外发出的日志流则统一加上了 "# " 作用域前缀！',
            heapNote: '最终范式：(返回值 (7, ["ok"]), 过滤后日志 ["# ok"])',
          },
        ],
      },
    ],
  },
  {
    id: 'reader-env-injection',
    num: '10',
    title: 'Reader r a 纯函数依赖注入与 (->) r 实例展开',
    shortTitle: 'Reader 依赖注入',
    enTitle: 'Reader r a Dependency Injection & (->) r Expansion',
    tagline:
      'Reader r a 本质上就是接收只读环境 r 的普通纯函数 r -> a；ask 读环境、local 临时覆写子作用域环境，Applicative 更能并行将同一配置广播给多个组件。',
    relatedChapterId: 13,
    relatedChapterLabel: '第 13 章 · 再来看看更多 Monad',
    variants: [
      {
        id: 'reader-ask-local',
        label: 'ask / local 局部覆写 · runReader (do a <- ask; b <- local (*2) ask; pure (a, b)) 10',
        shortLabel: 'ask / local 局部覆盖',
        expression: 'runReader (do { a <- ask; b <- local (*2) ask; pure (a, b) }) 10',
        summary:
          '逐步揭示 local (*2) 为什么只影响子计算的只读环境而不污染外层：它只是在把环境传入子函数之前先施加 (*2)，外层始终持有原始不可变引用 10。',
        ghciCode: 'runReader (do { a <- ask; b <- local (*2) ask; pure (a, b) }) 10',
        ghciLabel: 'Reader Monad · ask 读取与 local 作用域覆写',
        relatedChapterId: 13,
        steps: [
          {
            before: 'runReader (',
            redex: 'ask >>= \\a -> local (*2) ask >>= \\b -> pure (a, b)',
            after: ') 10',
            rule: '语法去糖 Desugar',
            ruleKind: 'desugar',
            explanation:
              '将 do 块去糖为嵌套 (>>=)。牢记 Reader 的核心实现：ask = Reader id，local f (Reader g) = Reader (g . f)。',
            heapNote: '准备把共享只读环境 r = 10 广播给整条函数链',
          },
          {
            before: '(\\r -> (\\a -> runReader (local (*2) ask >>= \\b -> pure (a, b)) r) (',
            redex: 'id 10',
            after: '))',
            rule: '定律展开 Reader (>>=)',
            ruleKind: 'law',
            explanation:
              '依据 (->) r 的 Monad 定义 (m >>= k) r = k (m r) r：第一段 ask 收到 r = 10 立即返回 10 绑定给 a，同时原始 r = 10 原封不动继续传递给右侧。',
            heapNote: '绑定：a ↦ 10 · 环境仍保持 r = 10',
          },
          {
            before: 'let b = ',
            redex: 'runReader (local (*2) ask) 10',
            after: ' in runReader (pure (10, b)) 10',
            rule: '定律展开 local',
            ruleKind: 'law',
            explanation:
              '展开 local (*2) ask = Reader (id . (*2))，向其注入外层环境 10。注意 (*2) 仅作用于传入子计算的局部视图，外层绑定 r = 10 丝毫未变！',
            heapNote: '子作用域变换：r_local = 10 * 2',
          },
          {
            before: 'let b = ',
            redex: 'id (10 * 2)',
            after: ' in (10, b)',
            rule: 'WHNF 强制求值',
            ruleKind: 'whnf',
            explanation:
              '子作用域内 10 * 2 归约为 20，经过 ask (即 id) 得到 b = 20；随后 pure (10, b) 忽略环境参数 r，直接返回二元组 (10, b)。',
            heapNote: '绑定：b ↦ 20 · 子作用域退出，外层环境依然为 10',
          },
          {
            before: '',
            redex: '(10, 20)',
            after: '',
            rule: '归约完成 Normal Form',
            ruleKind: 'share',
            explanation:
              '得到 (10, 20)：外层读取原始配置 10，local 内部读取加倍配置 20，实现了零可变状态、零副作用泄漏的词法作用域依赖注入。',
            heapNote: '最终范式：(10, 20)',
          },
        ],
      },
      {
        id: 'reader-applicative-fanout',
        label: 'Applicative 并行读取 · ((,) <$> (* 2) <*> (+ 10)) 5',
        shortLabel: '(->) r Applicative 广播',
        expression: '((,) <$> (* 2) <*> (+ 10)) 5',
        summary:
          '无需任何 Reader 包装器，直接展开纯函数类型 (->) r 的 Functor 与 Applicative 实例（又称 S-组合子），直观体会一次喂入配置 5、双路并行派生结果！',
        ghciCode: '((,) <$> (* 2) <*> (+ 10)) 5',
        ghciLabel: 'Function Applicative · 单环境双路广播',
        relatedChapterId: 13,
        steps: [
          {
            before: '((',
            redex: '(,) <$> (* 2)',
            after: ') <*> (+ 10)) 5',
            rule: '定律展开 (->) r Functor',
            ruleKind: 'law',
            explanation:
              '对纯函数类型 (->) r 而言，fmap 就是函数复合 (.)！因此 (,) <$> (* 2) 归约为 (,) . (* 2)，即 \\r -> (,) (r * 2)。',
            heapNote: 'Functor 实例：fmap = (.)',
          },
          {
            before: '',
            redex: '(((,) . (* 2)) <*> (+ 10)) 5',
            after: '',
            rule: '定律展开 (->) r Applicative',
            ruleKind: 'law',
            explanation:
              '函数类型的 (<*>) 即著名 SKI 组合子逻辑中的 S-组合子：(f <*> g) r = f r (g r)。同一份输入环境 5 将同时广播给左右两条纯函数路径！',
            heapNote: 'Applicative 实例：(f <*> g) r = f r (g r)',
          },
          {
            before: '((,) (',
            redex: '5 * 2',
            after: ')) (5 + 10)',
            rule: 'β-代换 Substitution',
            ruleKind: 'beta',
            explanation:
              '将 r = 5 同时代入左分支 ((,) . (* 2)) 5 与右分支 (+ 10) 5，得到二元组构造应用 (,) (5 * 2) (5 + 10)。两个子计算彼此完全独立！',
            heapNote: '左右子表达式互不依赖，具备天然并行性',
          },
          {
            before: '(',
            redex: '5 * 2',
            after: ', 5 + 10)',
            rule: 'WHNF 强制求值',
            ruleKind: 'whnf',
            explanation:
              '先归约第一分量 5 * 2 ⇒ 10，构造出 (10, 5 + 10)。',
            heapNote: '第一分量就绪：10',
          },
          {
            before: '(10, ',
            redex: '5 + 10',
            after: ')',
            rule: 'WHNF 强制求值',
            ruleKind: 'whnf',
            explanation:
              '再归约第二分量 5 + 10 ⇒ 15，所有算术 Thunk 归约完毕。',
            heapNote: '第二分量就绪：15',
          },
          {
            before: '',
            redex: '(10, 15)',
            after: '',
            rule: '归约完成 Normal Form',
            ruleKind: 'share',
            explanation:
              '最终结果为 (10, 15)！只需纯函数 Applicative，就能在不写任何显式变量 r 的前提下把一份配置同时分发给多个独立提取器。',
            heapNote: '最终范式：(10, 15)',
          },
        ],
      },
    ],
  },
  {
    id: 'functor-fusion',
    num: '11',
    title: 'Functor 融合定律与列表流融合',
    shortTitle: 'Functor 融合优化',
    enTitle: 'Functor Composition Law & Stream Fusion',
    tagline:
      'Functor 组合律 fmap f . fmap g == fmap (f . g) 不仅是数学美感，更是 GHC 消除中间临时列表、把多遍遍历压实为单遍流水线的理论基石。',
    relatedChapterId: 11,
    relatedChapterLabel: '第 11 章 · Functors、Applicative Functors 与 Monoids',
    variants: [
      {
        id: 'unfused-two-pass',
        label: '未融合两次遍历 · (fmap (+1) . fmap (*2)) [1, 2, 3]',
        shortLabel: '未融合：构造中间列表',
        expression: '(fmap (+1) . fmap (*2)) [1, 2, 3]',
        summary:
          '不应用 Functor 融合定律时，先由 fmap (*2) 构造并分配整条中间列表 [2, 4, 6]，再由外层 fmap (+1) 重新遍历一遍构造最终列表 [3, 5, 7]。',
        ghciCode: '(fmap (+1) . fmap (*2)) [1, 2, 3]',
        ghciLabel: '未融合两遍遍历 · 含中间列表分配',
        relatedChapterId: 11,
        steps: [
          {
            before: '',
            redex: '(fmap (+1) . fmap (*2)) [1, 2, 3]',
            after: '',
            rule: 'β-代换 (.)',
            ruleKind: 'beta',
            explanation:
              '按函数复合定义 (f . g) x = f (g x) 展开，变为嵌套两层 fmap：fmap (+1) (fmap (*2) [1, 2, 3])。',
            heapNote: '两层遍历嵌套，准备先构造内层中间列表',
          },
          {
            before: 'fmap (+1) (',
            redex: 'map (*2) [1, 2, 3]',
            after: ')',
            rule: '模式匹配 List Functor',
            ruleKind: 'pattern',
            explanation:
              '列表的 Functor 实例 fmap = map。内层 map (*2) 逐个拆解 [1, 2, 3] 并分配新的中间链表节点 (1*2) : (2*2) : (3*2) : []。',
            heapNote: '堆分配第 1 批：3 个中间 Cons 节点 [2, 4, 6]',
          },
          {
            before: '',
            redex: 'map (+1) [2, 4, 6]',
            after: '',
            rule: '模式匹配 List Functor',
            ruleKind: 'pattern',
            explanation:
              '外层 map (+1) 接着对刚刚分配的中间列表 [2, 4, 6] 做第二次遍历，再次分配 3 个新的 Cons 节点，而原中间列表随即成为待回收垃圾！',
            heapNote: '堆分配第 2 批：3 个最终 Cons 节点（总计 6 个 Cons 节点，3 个瞬间变垃圾）',
          },
          {
            before: '[',
            redex: '2 + 1',
            after: ', 4 + 1, 6 + 1]',
            rule: 'WHNF 强制求值',
            ruleKind: 'whnf',
            explanation:
              '逐项计算外层加一运算：2+1 ⇒ 3，4+1 ⇒ 5，6+1 ⇒ 7。',
            heapNote: '两遍遍历 + 中间列表 GC 压力',
          },
          {
            before: '',
            redex: '[3, 5, 7]',
            after: '',
            rule: '归约完成 Normal Form',
            ruleKind: 'share',
            explanation:
              '得到结果 [3, 5, 7]。虽然语义完全正确，但在百万级数据流上，多遍遍历构造并丢弃中间结构会白白消耗大量内存带宽与 GC 时间。',
            heapNote: '最终范式：[3, 5, 7]（累计分配 6 个列表节点）',
          },
        ],
      },
      {
        id: 'fused-single-pass',
        label: '融合单次遍历 · fmap ((+1) . (*2)) [1, 2, 3]',
        shortLabel: '融合：零中间列表',
        expression: 'fmap ((+1) . (*2)) [1, 2, 3]',
        summary:
          '运用 Functor 组合律把两次 fmap 改写为单次 fmap ((+1) . (*2))：每个元素在寄存流水线内一口气完成 (*2) 与 (+1)，零中间列表节点分配！',
        ghciCode: 'fmap ((+1) . (*2)) [1, 2, 3]',
        ghciLabel: 'Functor 融合 · 单次直通遍历',
        relatedChapterId: 11,
        steps: [
          {
            before: '',
            redex: '(fmap (+1) . fmap (*2)) [1, 2, 3]',
            after: '',
            rule: 'Functor 组合融合律',
            ruleKind: 'law',
            explanation:
              '应用 Functor 第二定律 fmap f . fmap g == fmap (f . g)（GHC 中亦可通过 RULES "map/map" 自动触发），直接把两次结构遍历合二为一！',
            heapNote: '代数改写：消除整层中间列表结构',
          },
          {
            before: '',
            redex: 'map (\\x -> (x * 2) + 1) [1, 2, 3]',
            after: '',
            rule: 'β-代换融合管道',
            ruleKind: 'beta',
            explanation:
              '复合函数 (+1) . (*2) 内联为单元素纯变换 \\x -> x * 2 + 1，随后仅对原列表 [1, 2, 3] 执行一次线性遍历。',
            heapNote: '堆分配：仅分配最终所需的 3 个 Cons 节点，0 个中间节点',
          },
          {
            before: '[',
            redex: '1 * 2 + 1',
            after: ', 2 * 2 + 1, 3 * 2 + 1]',
            rule: 'WHNF 强制求值',
            ruleKind: 'whnf',
            explanation:
              '首元素 1 直接在单步内完成乘 2 加 1 得 3，中间值 2 无需装箱写入任何临时链表节点。',
            heapNote: '元素 1 → 3（零中间列表分配）',
          },
          {
            before: '[3, ',
            redex: '2 * 2 + 1',
            after: ', 3 * 2 + 1]',
            rule: 'WHNF 强制求值',
            ruleKind: 'whnf',
            explanation:
              '第二元素 2 直接归约为 5，第三元素 3 紧随其后直接归约为 7。',
            heapNote: '元素 2 → 5，元素 3 → 7（单次遍历完成）',
          },
          {
            before: '',
            redex: '[3, 5, 7]',
            after: '',
            rule: '归约完成 Normal Form',
            ruleKind: 'share',
            explanation:
              '结果与未融合版本 100% 等价，但遍历次数减半、中间链表分配降至零！这就是为什么 Haskell 极度强调遵守 Typeclass 代数定律。',
            heapNote: '最终范式：[3, 5, 7]（累计仅分配 3 个节点 · 零垃圾中间列表）',
          },
        ],
      },
    ],
  },
  {
    id: 'lens-focus-update',
    num: '12',
    title: 'Lens 不可变深层聚焦与 over / set 等式归约',
    shortTitle: 'Lens 深层聚焦更新',
    enTitle: 'Van Laarhoven Lens Composition & Immutable Update',
    tagline:
      '面对多层嵌套不可变结构，Van Laarhoven Lens 只需标准函数复合 (.) 就能直达深层字段，借助 Identity Functor 一步完成不可变更新与外层自动重建。',
    relatedChapterId: 14,
    relatedChapterLabel: '第 14 章 · Zippers 数据结构',
    variants: [
      {
        id: 'manual-nested-update',
        label: '手写嵌套更新 · let ((a, b), c) = ((1, 2), 3) in ((a, b + 10), c)',
        shortLabel: '手写逐层拆包重建',
        expression: 'let ((a, b), c) = ((1, 2), 3) in ((a, b + 10), c)',
        summary:
          '演示不借助 Lens 时更新嵌套不可变结构 ((1, 2), 3) 内部第二字段的繁琐过程：必须手动逐层拆包所有外层字段，再反向逐层重新拼装。',
        ghciCode: 'let ((a, b), c) = ((1, 2), 3) in ((a, b + 10), c)',
        ghciLabel: '手写嵌套模式匹配更新',
        relatedChapterId: 14,
        steps: [
          {
            before: 'let ',
            redex: '((a, b), c) = ((1, 2), 3)',
            after: ' in ((a, b + 10), c)',
            rule: '模式匹配 Pattern Match',
            ruleKind: 'pattern',
            explanation:
              '首先拆开最外层二元组，把左侧子元组绑定为 (a, b) = (1, 2)，把未修改的右侧分量绑定为 c = 3。',
            heapNote: '第 1 层拆包：outer_fst ↦ (1, 2)，c ↦ 3',
          },
          {
            before: 'let ',
            redex: '(a, b) = (1, 2)',
            after: ', c = 3 in ((a, b + 10), c)',
            rule: '模式匹配 Pattern Match',
            ruleKind: 'pattern',
            explanation:
              '再拆开内层二元组，显式记住兄弟字段 a = 1 与目标字段 b = 2。若嵌套 4–5 层记录，这种手工拆包代码会迅速失控。',
            heapNote: '第 2 层拆包：a ↦ 1，b ↦ 2',
          },
          {
            before: '((1, ',
            redex: '2 + 10',
            after: '), 3)',
            rule: 'WHNF 强制求值',
            ruleKind: 'whnf',
            explanation:
              '对目标字段执行纯更新 2 + 10 ⇒ 12，所有未修改字段 a = 1 与 c = 3 原样保留。',
            heapNote: '局部更新：2 → 12',
          },
          {
            before: '(',
            redex: '(1, 12)',
            after: ', 3)',
            rule: '结构重建 Rebuild',
            ruleKind: 'share',
            explanation:
              '必须手工按原样重新构造内层元组 (1, 12) 与外层元组 ((1, 12), 3)，更新逻辑与路径导航逻辑硬编码耦合成一团，无法复用。',
            heapNote: '手工逐层重建两层元组',
          },
          {
            before: '',
            redex: '((1, 12), 3)',
            after: '',
            rule: '归约完成 Normal Form',
            ruleKind: 'share',
            explanation:
              '得到更新后的不可变结构 ((1, 12), 3)。虽然保持了不可变性，但路径本身不是一等值，换个字段或改写读取函数就得重写一遍嵌套代码。',
            heapNote: '最终范式：((1, 12), 3)',
          },
        ],
      },
      {
        id: 'van-laarhoven-lens-over',
        label: 'Van Laarhoven Lens · over (_1 . _2) (+10) ((1, 2), 3)',
        shortLabel: 'Lens (_1 . _2) 组合更新',
        expression: 'over (_1 . _2) (+10) ((1, 2), 3)',
        summary:
          '完整展开 Van Laarhoven Lens 的神奇归约：_1 与 _2 直接用标准函数复合 (.) 拼接，再由 over 注入 Identity Functor 自动完成“深层聚焦 + 沿路 fmap 重建”！',
        ghciCode: 'over (_1 . _2) (+10) ((1, 2), 3)',
        ghciLabel: 'Van Laarhoven Lens · over (_1 . _2) 归约',
        relatedChapterId: 14,
        steps: [
          {
            before: '',
            redex: 'over (_1 . _2) (+10) ((1, 2), 3)',
            after: '',
            rule: '定律展开 over',
            ruleKind: 'law',
            explanation:
              'Van Laarhoven Lens 的更新函数定义为 over l f s = runIdentity (l (Identity . f) s)。此处组合聚焦器 l = _1 . _2。',
            heapNote: '定义：_1 f (x, y) = fmap (\\x\' -> (x\', y)) (f x)；_2 f (x, y) = fmap (\\y\' -> (x, y\')) (f y)',
          },
          {
            before: 'runIdentity (',
            redex: '_1 (_2 (Identity . (+10))) ((1, 2), 3)',
            after: ')',
            rule: 'β-代换 (.)',
            ruleKind: 'beta',
            explanation:
              '因为两个 Lens 都是形如 (a -> f a) -> (s -> f s) 的普通函数，(_1 . _2) g 直接展开为 _1 (_2 g)！无需任何专用组合运算符。',
            heapNote: '标准函数复合 (.) 实现从外向内聚焦穿层',
          },
          {
            before: 'runIdentity (fmap (\\p -> (p, 3)) (',
            redex: '_2 (Identity . (+10)) (1, 2)',
            after: '))',
            rule: 'β-代换 _1 聚焦',
            ruleKind: 'beta',
            explanation:
              '_1 将外层元组 ((1, 2), 3) 拆开，把右兄弟 3 保存在外层重建回调 (\\p -> (p, 3)) 中，把左子元组 (1, 2) 交给内层 _2 处理。',
            heapNote: '外层 _1 暂存兄弟 3，深入左侧 (1, 2)',
          },
          {
            before: 'runIdentity (fmap (\\p -> (p, 3)) (fmap (\\b\' -> (1, b\')) (',
            redex: 'Identity (2 + 10)',
            after: ')))',
            rule: 'β-代换 _2 聚焦',
            ruleKind: 'beta',
            explanation:
              '_2 聚焦到目标值 2，对其施加 Identity . (+10) 得到 Identity 12，同时把内层兄弟 1 保存在内层重建回调 (\\b\' -> (1, b\')) 中。',
            heapNote: '命中焦点：2 + 10 ⇒ Identity 12',
          },
          {
            before: 'runIdentity (',
            redex: 'fmap (\\p -> (p, 3)) (Identity (1, 12))',
            after: ')',
            rule: 'Functor 沿路回溯重建',
            ruleKind: 'law',
            explanation:
              'Identity 的 Functor 实例依次执行两层重建回调：先将 12 装回 (1, 12)，再将 (1, 12) 装回 ((1, 12), 3)，零样板代码且 100% 不可变共享！',
            heapNote: '沿途自动重建：12 → (1, 12) → ((1, 12), 3)',
          },
          {
            before: '',
            redex: '((1, 12), 3)',
            after: '',
            rule: '归约完成 Normal Form',
            ruleKind: 'share',
            explanation:
              'runIdentity 剥去零开销 newtype 外壳得到 ((1, 12), 3)。同一条组合路径 (_1 . _2) 换成 view 即可读取 2、换成 set 即可覆写，真正做到“聚焦路径即一等公民”！',
            heapNote: '最终范式：((1, 12), 3)',
          },
        ],
      },
    ],
  },
];

function exportReductionScenarios() {
  const mod = loadTsDataModule('src/data/reductionScenarios.ts', {
    ref: (v) => ({ value: v }),
  });
  const baseScenarios = structuredClone(mod.REDUCTION_SCENARIOS).map((s) => {
    delete s.relatedH99Ids;
    if (Array.isArray(s.variants)) {
      s.variants = s.variants.map((v) => {
        delete v.relatedH99Ids;
        return v;
      });
    }
    return s;
  });
  const allScenarios = [...baseScenarios, ...NEW_REDUCTION_SCENARIOS];
  writeJson('reduction_scenarios.json', allScenarios);
  return allScenarios.length;
}

// ============================================================================
// 4. Export + Enrich Typeclass Graph (20 nodes in 1160x680, 15 typedHoles) -> typeclass_graph.json
// ============================================================================

// Spacious 1160 x 680 logical coordinates:
// Min horizontal gap on same row = 170px (>= 165px)
// Min vertical gap between rows  = 140px (>= 105px)
// Min pairwise Euclidean dist    = 140px (>= 110px)
const SPACIOUS_CLUSTERS = [
  {
    id: 'value-algebra',
    labelZh: '值比较与代数',
    labelEn: 'Value & Algebra',
    x: 24,
    y: 24,
    width: 204,
    height: 632,
  },
  {
    id: 'container-effect',
    labelZh: '容器与效应脊柱',
    labelEn: 'Container & Effect Spine',
    x: 252,
    y: 24,
    width: 516,
    height: 632,
  },
  {
    id: 'traversal-dual',
    labelZh: '遍历与对偶结构',
    labelEn: 'Traversal & Dual-Param',
    x: 792,
    y: 24,
    width: 344,
    height: 302,
  },
  {
    id: 'generalised-morphism',
    labelZh: '广义态射与光学',
    labelEn: 'Generalised Morphisms',
    x: 792,
    y: 348,
    width: 344,
    height: 308,
  },
];

const NODE_LAYOUT_AND_META = {
  Eq: {
    x: 126, y: 125,
    zhSubtitle: '等价关系契约',
    categoryBridge: '在集合（Hask 对象）上定义等价关系，是构建商结构与确定性查表的前提。',
  },
  Ord: {
    x: 126, y: 265,
    zhSubtitle: '全序比较结构',
    categoryBridge: '在对象上赋予线性全序结构，使偏序范畴（Poset）中的单调排序与二分检索良定义。',
  },
  Semigroup: {
    x: 126, y: 430,
    zhSubtitle: '结合二元合并',
    categoryBridge: '配备结合二元运算的代数结构，相当于缺少单位态射的半范畴（Semicategory）。',
  },
  Monoid: {
    x: 126, y: 570,
    zhSubtitle: '幺半群聚合器',
    categoryBridge: '在范畴论中，幺半群恰好等价于“只有一个对象的范畴”，元素即态射、(<>) 即复合、mempty 即恒等态射。',
  },
  Functor: {
    x: 342, y: 125,
    zhSubtitle: '结构保持映射',
    categoryBridge: 'Hask 到 Hask 的自函子（Endofunctor），将对象与态射保结构地映射到新上下文中。',
  },
  Applicative: {
    x: 342, y: 265,
    zhSubtitle: '独立上下文应用',
    categoryBridge: '等价于强松弛幺半函子（Lax Monoidal Functor），保持乘积张量结构与单位对象。',
  },
  Alternative: {
    x: 512, y: 265,
    zhSubtitle: '函子层级幺半群',
    categoryBridge: '在 Applicative 函子层级引入空分支与备选合并，是类型构造子维度上的 Monoid。',
  },
  Monad: {
    x: 342, y: 430,
    zhSubtitle: '顺序效应链',
    categoryBridge: '自函子范畴上的幺半群（Monoid in the Category of Endofunctors），以 return 为单位、join 为乘法。',
  },
  MonadFail: {
    x: 512, y: 430,
    zhSubtitle: '可失败模式协议',
    categoryBridge: '为支持语义化空态/失败态的 Monad 提供带诊断信息的零元态射 fail。',
  },
  MonadTrans: {
    x: 682, y: 430,
    zhSubtitle: '单子变换器提升',
    categoryBridge: '提供从底层单子 m 到复合单子 t m 的规范单子同态（Monad Morphism）lift。',
  },
  MonadIO: {
    x: 342, y: 570,
    zhSubtitle: '贯穿栈底 IO',
    categoryBridge: '确立从基底 IO 单子到任意复合效应单子 m 的保结构单子同态 liftIO。',
  },
  MonadReader: {
    x: 512, y: 570,
    zhSubtitle: '隐式只读环境',
    categoryBridge: '刻画由指数对象 (->) r 诱导的 Reader 效应能力，支持无污染的局部环境基变更 local。',
  },
  MonadState: {
    x: 682, y: 570,
    zhSubtitle: '纯函数状态机',
    categoryBridge: '源自乘积 (× s) 与指数 (s ->) 伴随函子对（Adjunction）自然诱导出的状态单子。',
  },
  Bifunctor: {
    x: 878, y: 125,
    zhSubtitle: '双参数协变映射',
    categoryBridge: '从乘积范畴 Hask × Hask 映到 Hask 的双协变函子，同时保结构地变换两个正交通道。',
  },
  Foldable: {
    x: 1050, y: 125,
    zhSubtitle: '可折叠聚合',
    categoryBridge: '把任意容器结构沿元素序列同态映入目标 Monoid，统一归纳各类集合的归约操作。',
  },
  Comonad: {
    x: 878, y: 265,
    zhSubtitle: '单子的范畴对偶',
    categoryBridge: '将 Monad 的全部态射箭头反向（余单位 extract、余乘法 duplicate），刻画带局部焦点的上下文结构。',
  },
  Traversable: {
    x: 1050, y: 265,
    zhSubtitle: '保序效应翻转',
    categoryBridge: '借助 Applicative 分配律将内外两层函子顺序互换 t (f a) -> f (t a) 的结构化遍历。',
  },
  Category: {
    x: 878, y: 430,
    zhSubtitle: '抽象态射复合',
    categoryBridge: '直接把范畴公理（恒等态射 id 与结合复合 .）公理化为 Haskell 类型类，超越普通函数 (->)。',
  },
  Arrow: {
    x: 1050, y: 430,
    zhSubtitle: '广义计算管道',
    categoryBridge: '在 Category 之上扩展乘积路由能力（Strong/Cartesian 结构），介于 Applicative 与 Monad 之间。',
  },
  Profunctor: {
    x: 964, y: 570,
    zhSubtitle: '逆协变转换器',
    categoryBridge: '从 Hask^op × Hask 映到 Hask 的双函子（输入逆变、输出协变），是现代 Profunctor Optics 的统一基石。',
  },
};

const NEW_TYPECLASS_NODES = [
  {
    id: 'MonadIO',
    cluster: 'container-effect',
    x: NODE_LAYOUT_AND_META.MonadIO.x,
    y: NODE_LAYOUT_AND_META.MonadIO.y,
    zhSubtitle: NODE_LAYOUT_AND_META.MonadIO.zhSubtitle,
    categoryBridge: NODE_LAYOUT_AND_META.MonadIO.categoryBridge,
    kind: '(* -> *) -> Constraint',
    kindShort: '* -> *',
    module: 'Control.Monad.IO.Class (base)',
    hackageUrl: 'https://hackage.haskell.org/package/base/docs/Control-Monad-IO-Class.html',
    chapterId: 13,
    chapterLabel: '第 13 章 · 再来看看更多 Monad',
    superclasses: ['Monad'],
    subclasses: [],
    companions: ['MonadTrans'],
    intuition:
      '允许任意以 IO 为底层的 Monad（或 Transformer 栈）通过 liftIO 直接嵌入真实 IO 动作，而无需手写一连串嵌套的 lift . lift。',
    minimalDefinition: '{-# MINIMAL liftIO #-}',
    coreSignature: `class Monad m => MonadIO m where
  liftIO :: IO a -> m a`,
    laws: [
      {
        name: '保持单位元 (Identity)',
        equation: 'liftIO . return == return',
        explanation: '把纯值先包进 IO 再提升到 m，等价于直接用 m 的 return/pure 包装，不得引入额外副作用。',
      },
      {
        name: '保持绑定组合 (Composition)',
        equation: 'liftIO (m >>= f) == liftIO m >>= (liftIO . f)',
        explanation: 'liftIO 必须是一个 Monad 同态（Monad Morphism），先在 IO 内部顺序组合再提升，等价于分别提升后再在 m 中组合。',
      },
    ],
    instances: [
      {
        typeName: 'IO',
        behavior: '基础平凡实例：liftIO = id，零成本直通。',
        example: 'liftIO (putStrLn "hi") :: IO ()',
      },
      {
        typeName: 'ReaderT r m / StateT s m',
        behavior: '只要内层 m 满足 MonadIO m，自动递归定义为 liftIO = lift . liftIO，贯穿任意深度栈层。',
        example: 'runReaderT (liftIO getLine) config',
      },
      {
        typeName: 'ExceptT e m',
        behavior: '将底层 IO 动作提升进可失败的计算栈中，默认包装为 Right 结果继续传递。',
        example: 'runExceptT (liftIO (pure 42) :: ExceptT String IO Int)',
      },
    ],
    ghciExample: ':t liftIO',
  },
  {
    id: 'MonadTrans',
    cluster: 'container-effect',
    x: NODE_LAYOUT_AND_META.MonadTrans.x,
    y: NODE_LAYOUT_AND_META.MonadTrans.y,
    zhSubtitle: NODE_LAYOUT_AND_META.MonadTrans.zhSubtitle,
    categoryBridge: NODE_LAYOUT_AND_META.MonadTrans.categoryBridge,
    kind: '((* -> *) -> * -> *) -> Constraint',
    kindShort: '(* -> *) -> * -> *',
    module: 'Control.Monad.Trans.Class (transformers)',
    hackageUrl: 'https://hackage.haskell.org/package/transformers/docs/Control-Monad-Trans-Class.html',
    chapterId: 13,
    chapterLabel: '第 13 章 · 再来看看更多 Monad',
    superclasses: [],
    subclasses: [],
    companions: ['Monad', 'MonadIO', 'MonadReader', 'MonadState'],
    intuition:
      'Monad 变换器的统一提升接口：给定一层新的效应外壳 t（如 StateT、ReaderT、ExceptT），lift 负责把内层 Monad m 的计算无缝提升到组合栈 t m 中。',
    minimalDefinition: '{-# MINIMAL lift #-}',
    coreSignature: `class MonadTrans t where
  lift :: Monad m => m a -> t m a`,
    laws: [
      {
        name: '保持纯值提升 (Identity)',
        equation: 'lift . return == return',
        explanation: '将内层单子的纯返回动作提升到外层变换器中，必须等价于外层自身的 return，不触发外层额外状态或失败分支。',
      },
      {
        name: '保持顺序组合 (Composition)',
        equation: 'lift (m >>= f) == lift m >>= (lift . f)',
        explanation: 'lift 必须严格保持内层 Monad 的绑定结构，保证在组合栈中重构代码块不改变语义。',
      },
    ],
    instances: [
      {
        typeName: 'ReaderT r',
        behavior: '忽略只读环境参数 r，直接执行内层 m a：lift m = ReaderT (\\_ -> m)。',
        example: 'lift (Just 42) :: ReaderT Env Maybe Int',
      },
      {
        typeName: 'StateT s',
        behavior: '原样透传当前状态 s，把内层结果 a 打包为 (a, s)：lift m = StateT (\\s -> fmap (\\a -> (a, s)) m)。',
        example: 'lift (Right 1) :: StateT Int (Either String) Int',
      },
      {
        typeName: 'ExceptT e / MaybeT',
        behavior: '将内层动作的结果包裹为 Right 或 Just，表示该内层步骤本身未触发外层异常。',
        example: 'lift [1, 2] :: MaybeT [] Int',
      },
    ],
    ghciExample: ':k MonadTrans',
  },
  {
    id: 'Profunctor',
    cluster: 'generalised-morphism',
    x: NODE_LAYOUT_AND_META.Profunctor.x,
    y: NODE_LAYOUT_AND_META.Profunctor.y,
    zhSubtitle: NODE_LAYOUT_AND_META.Profunctor.zhSubtitle,
    categoryBridge: NODE_LAYOUT_AND_META.Profunctor.categoryBridge,
    kind: '(* -> * -> *) -> Constraint',
    kindShort: '* -> * -> *',
    module: 'Data.Profunctor (profunctors)',
    hackageUrl: 'https://hackage.haskell.org/package/profunctors/docs/Data-Profunctor.html',
    chapterId: 13,
    chapterLabel: '第 13 章 · 再来看看更多 Monad',
    superclasses: [],
    subclasses: [],
    companions: ['Bifunctor', 'Arrow', 'Category'],
    intuition:
      '抽象“带输入端口与输出端口的转换器 p a b”：第一类型参数 a 逆变（lmap 预处理输入），第二类型参数 b 协变（rmap 后处理输出），是函数 (->)、Arrow 与现代 Optics/Lens 的统一数学基石。',
    minimalDefinition: '{-# MINIMAL dimap | (lmap, rmap) #-}',
    coreSignature: `class Profunctor p where
  dimap :: (a -> b) -> (c -> d) -> p b c -> p a d
  lmap  :: (a -> b) -> p b c -> p a c
  rmap  :: (b -> c) -> p a b -> p a c`,
    laws: [
      {
        name: '双端恒等律 (Identity)',
        equation: 'dimap id id == id',
        explanation: '不对输入做预处理、也不对输出做后处理时，原转换器保持完全不变。',
      },
      {
        name: '逆协变组合律 (Composition)',
        equation: 'dimap (f . g) (h . i) == dimap g h . dimap f i',
        explanation: '注意输入端（逆变）函数复合顺序反转、输出端（协变）函数复合顺序保持，这是逆变函子与协变函子结合的核心特征。',
      },
    ],
    instances: [
      {
        typeName: '(->) (纯函数)',
        behavior: '最直观的 Profunctor：dimap pre post f = post . f . pre，先用 pre 适配输入，再跑 f，最后用 post 适配输出。',
        example: 'dimap length (*2) (+1) "abc"  -- 8',
      },
      {
        typeName: 'Kleisli m',
        behavior: '包裹效应函数 a -> m b；lmap 预处理输入 a，rmap 通过 fmap 后处理输出 b。',
        example: 'dimap read show (Kleisli safeSqrt)',
      },
      {
        typeName: 'Star f / Forget r',
        behavior: '现代 Profunctor Optics 库（如 optics / lens）用不同 Profunctor 实例统一编码 Lens、Prism、Traversal 与 Getter。',
      },
    ],
    ghciExample: 'dimap length (*2) (+1) "haskell"',
  },
  {
    id: 'Comonad',
    cluster: 'traversal-dual',
    x: NODE_LAYOUT_AND_META.Comonad.x,
    y: NODE_LAYOUT_AND_META.Comonad.y,
    zhSubtitle: NODE_LAYOUT_AND_META.Comonad.zhSubtitle,
    categoryBridge: NODE_LAYOUT_AND_META.Comonad.categoryBridge,
    kind: '(* -> *) -> Constraint',
    kindShort: '* -> *',
    module: 'Control.Comonad (comonad)',
    hackageUrl: 'https://hackage.haskell.org/package/comonad/docs/Control-Comonad.html',
    chapterId: 14,
    chapterLabel: '第 14 章 · Zippers 数据结构',
    superclasses: ['Functor'],
    subclasses: [],
    companions: ['Monad'],
    intuition:
      'Monad 的精确范畴对偶：Monad 把值装进效应盒并压平，Comonad 则保证总能从带焦点的非空上下文中 extract 取出当前值，并通过 extend 将局部邻域规则广播至整棵结构（如 Zipper、无限流、细胞自动机与电子表格）。',
    minimalDefinition: '{-# MINIMAL extract, (duplicate | extend) #-}',
    coreSignature: `class Functor w => Comonad w where
  extract   :: w a -> a
  duplicate :: w a -> w (w a)
  extend    :: (w a -> b) -> w a -> w b`,
    laws: [
      {
        name: '左余单位律 (Left Identity)',
        equation: 'extend extract == id',
        explanation: '在每个位置仅取出当前焦点值，重构出的整个上下文结构必须与原结构完全一致。',
      },
      {
        name: '右余单位律 (Right Identity)',
        equation: 'extract . extend f == f',
        explanation: '先全局扩展局部计算 f 再取当前焦点，等价于直接在当前焦点上下文上执行 f。',
      },
      {
        name: '余结合律 (Associativity)',
        equation: 'extend f . extend g == extend (f . extend g)',
        explanation: '连续两次邻域演化可等价融合为一次复合演化，是 Monad 结合律的镜像对偶。',
      },
    ],
    instances: [
      {
        typeName: 'NonEmpty a / Stream a',
        behavior: 'extract 返回表头焦点，duplicate 返回全部非空后缀列表，天然支持滑动窗口计算。',
        example: 'extract (1 :| [2, 3])  -- 1',
      },
      {
        typeName: 'ListZipper a / TreeZipper a',
        behavior: 'extract 返回当前光标焦点，extend 将依赖左右邻域的规则（如康威生命游戏或一维卷积）同时施加到每个位置。',
        example: 'extend localAverage zipper',
      },
      {
        typeName: 'Env e a  (同构于 (e, a))',
        behavior: 'Reader 的对偶，携带随行环境标签 e 与值 a；extract 丢弃标签取出值 a。',
        example: 'extract ("meta", 42)  -- 42',
      },
    ],
    ghciExample: 'extract (1 :| [2, 3])',
  },
  {
    id: 'MonadReader',
    cluster: 'container-effect',
    x: NODE_LAYOUT_AND_META.MonadReader.x,
    y: NODE_LAYOUT_AND_META.MonadReader.y,
    zhSubtitle: NODE_LAYOUT_AND_META.MonadReader.zhSubtitle,
    categoryBridge: NODE_LAYOUT_AND_META.MonadReader.categoryBridge,
    kind: '* -> (* -> *) -> Constraint',
    kindShort: '* -> (* -> *)',
    module: 'Control.Monad.Reader (mtl)',
    hackageUrl: 'https://hackage.haskell.org/package/mtl/docs/Control-Monad-Reader.html',
    chapterId: 13,
    chapterLabel: '第 13 章 · 再来看看更多 Monad',
    superclasses: ['Monad'],
    subclasses: [],
    companions: ['MonadState', 'MonadTrans'],
    intuition:
      'mtl 风格的只读环境依赖注入接口：通过 ask / reader 读取隐式环境配置，通过 local 在局部子计算中临时变换环境而不污染外层调用者，彻底解耦业务函数与具体变换器栈顺序。',
    minimalDefinition: '{-# MINIMAL (ask | reader), local #-}',
    coreSignature: `class Monad m => MonadReader r m | m -> r where
  ask    :: m r
  local  :: (r -> r) -> m a -> m a
  reader :: (r -> a) -> m a`,
    laws: [
      {
        name: '局部恒等律 (Local Identity)',
        equation: 'local id m == m',
        explanation: '不对只读环境做任何变换时，local 必须原样保留子计算行为。',
      },
      {
        name: '局部复合律 (Local Composition)',
        equation: 'local f (local g m) == local (g . f) m',
        explanation: '外层先变换 f 再进入内层变换 g，等价于一次性按 g . f 变换环境。',
      },
      {
        name: '读取隔离律 (Ask under Local)',
        equation: 'local f ask == fmap f ask',
        explanation: '在局部修改后的环境中直接 ask，等价于先 ask 再对读出的配置应用纯函数 f。',
      },
    ],
    instances: [
      {
        typeName: '(->) r',
        behavior: '最原始的函数实例：ask = id，local f g = g . f。',
        example: 'local (+10) (*2) 5  -- 30',
      },
      {
        typeName: 'ReaderT r m',
        behavior: '生产后端 ReaderT Env IO 模式的核心实例，无需手写 lift 即可跨多层读取全局配置与连接池。',
        example: 'runReaderT (asks dbHost) appEnv',
      },
      {
        typeName: 'StateT s m / ExceptT e m',
        behavior: '只要内层 m 满足 MonadReader r m，自动透传 ask 与 local 到内层，免去繁琐 lift。',
        example: 'ask :: StateT Int (Reader Config) Config',
      },
    ],
    ghciExample: 'runReader (do a <- ask; b <- local (*2) ask; pure (a, b)) 10',
  },
  {
    id: 'MonadState',
    cluster: 'container-effect',
    x: NODE_LAYOUT_AND_META.MonadState.x,
    y: NODE_LAYOUT_AND_META.MonadState.y,
    zhSubtitle: NODE_LAYOUT_AND_META.MonadState.zhSubtitle,
    categoryBridge: NODE_LAYOUT_AND_META.MonadState.categoryBridge,
    kind: '* -> (* -> *) -> Constraint',
    kindShort: '* -> (* -> *)',
    module: 'Control.Monad.State (mtl)',
    hackageUrl: 'https://hackage.haskell.org/package/mtl/docs/Control-Monad-State.html',
    chapterId: 13,
    chapterLabel: '第 13 章 · 再来看看更多 Monad',
    superclasses: ['Monad'],
    subclasses: [],
    companions: ['MonadReader', 'MonadTrans'],
    intuition:
      'mtl 风格的纯函数式状态读写接口：将 get、put、modify\' 与 gets 抽象为能力约束，让状态机逻辑可在纯 State s 测试栈与生产 StateT s IO 栈之间无缝切换。',
    minimalDefinition: '{-# MINIMAL state | (get, put) #-}',
    coreSignature: `class Monad m => MonadState s m | m -> s where
  get   :: m s
  put   :: s -> m ()
  state :: (s -> (a, s)) -> m a`,
    laws: [
      {
        name: '读后即写恒等 (Get-Put)',
        equation: 'get >>= put == pure ()',
        explanation: '把当前状态原样写回不会改变任何状态，也不产生额外效应。',
      },
      {
        name: '写后即读一致 (Put-Get)',
        equation: 'put s >> get == put s >> pure s',
        explanation: '写入状态 s 后立刻读取，必定精确返回刚刚写入的 s。',
      },
      {
        name: '覆写覆盖律 (Put-Put)',
        equation: 'put s1 >> put s2 == put s2',
        explanation: '连续两次写入状态时，后者完全覆盖前者，不残留旧态。',
      },
    ],
    instances: [
      {
        typeName: 'StateT s m (Strict / Lazy)',
        behavior: '直接封装状态转换函数 s -> m (a, s)；生产代码一律优先选 Strict 版本配 modify\' 防 Thunk 堆积。',
        example: 'runState (modify\' (+1) >> gets (*10)) 4  -- (50, 5)',
      },
      {
        typeName: 'ReaderT r m / ExceptT e m',
        behavior: '当内层 m 满足 MonadState s m 时自动将 get / put 提升至外层栈，零样板组合。',
        example: 'modify (+1) :: ExceptT String (State Int) ()',
      },
    ],
    ghciExample: 'runState (modify\' (*2) >> gets (+1)) 5',
  },
];

// Clean edges referencing the 20 nodes (TypeclassGraphView computes smooth cubic Bezier curves from node centers!)
const CLEAN_TYPECLASS_EDGES = [
  { id: 'eq-ord', from: 'Eq', to: 'Ord', relation: 'superclass' },
  { id: 'semigroup-monoid', from: 'Semigroup', to: 'Monoid', relation: 'superclass' },
  { id: 'functor-applicative', from: 'Functor', to: 'Applicative', relation: 'superclass' },
  { id: 'applicative-alternative', from: 'Applicative', to: 'Alternative', relation: 'superclass' },
  { id: 'applicative-monad', from: 'Applicative', to: 'Monad', relation: 'superclass' },
  { id: 'monad-monadfail', from: 'Monad', to: 'MonadFail', relation: 'superclass' },
  { id: 'monad-monadio', from: 'Monad', to: 'MonadIO', relation: 'superclass' },
  { id: 'monad-monadreader', from: 'Monad', to: 'MonadReader', relation: 'superclass' },
  { id: 'monad-monadstate', from: 'Monad', to: 'MonadState', relation: 'superclass' },
  { id: 'monad-monadtrans', from: 'Monad', to: 'MonadTrans', relation: 'conceptual', label: 'lift' },
  { id: 'monadtrans-monadio', from: 'MonadTrans', to: 'MonadIO', relation: 'conceptual', label: 'liftIO' },
  { id: 'monadtrans-monadreader', from: 'MonadTrans', to: 'MonadReader', relation: 'conceptual', label: 'ReaderT' },
  { id: 'monadtrans-monadstate', from: 'MonadTrans', to: 'MonadState', relation: 'conceptual', label: 'StateT' },
  { id: 'functor-bifunctor', from: 'Functor', to: 'Bifunctor', relation: 'conceptual', label: '双参数扩展' },
  { id: 'functor-comonad', from: 'Functor', to: 'Comonad', relation: 'superclass' },
  { id: 'monad-comonad', from: 'Monad', to: 'Comonad', relation: 'conceptual', label: '范畴对偶' },
  { id: 'functor-traversable', from: 'Functor', to: 'Traversable', relation: 'superclass' },
  { id: 'foldable-traversable', from: 'Foldable', to: 'Traversable', relation: 'superclass' },
  { id: 'category-arrow', from: 'Category', to: 'Arrow', relation: 'superclass' },
  { id: 'monad-arrow', from: 'Monad', to: 'Arrow', relation: 'conceptual', label: 'Kleisli m' },
  { id: 'profunctor-arrow', from: 'Profunctor', to: 'Arrow', relation: 'conceptual', label: 'Strong' },
];

const NEW_TYPED_HOLES = [
  {
    id: 'hole-traverse-maybe',
    title: 'Traversable 效应翻转空洞',
    conceptTag: 'Traversable · traverse',
    relatedTypeclass: 'Traversable',
    exprBefore: 'traverse ',
    exprAfter: ' [Just 1, Just 2] :: Maybe [Int]',
    holeDisplay: '_',
    fullTemplate: 'traverse _ [Just 1, Just 2] :: Maybe [Int]',
    inferredHoleType: 'Maybe Int -> Maybe Int',
    ghcHoleDiagnostic: `• Found hole: _ :: Maybe Int -> Maybe Int
• In the first argument of ‘traverse’, namely ‘_’
  In the expression: traverse _ [Just (1 :: Int), Just 2] :: Maybe [Int]`,
    unificationSteps: [
      {
        step: 1,
        source: 'traverse',
        constraint: '(Traversable t, Applicative f) => (a -> f b) -> t a -> f (t b)',
        detail: 'traverse 用带效应的函数 (a -> f b) 遍历容器 t a，并将内外两层容器翻转为 f (t b)。',
      },
      {
        step: 2,
        source: '[Just 1, Just 2]',
        constraint: 't ~ [],  a ~ Maybe Int',
        detail: '输入是元素类型为 Maybe Int 的列表，因此外层可遍历容器 t 统一为 []，元素类型 a 统一为 Maybe Int。',
      },
      {
        step: 3,
        source: ':: Maybe [Int]',
        constraint: 'f (t b) ~ Maybe [Int]  ⇒  f ~ Maybe,  b ~ Int',
        detail: '结果标注将效应层 f 统一为 Maybe，将内部元素类型 b 统一为 Int。',
      },
      {
        step: 4,
        source: '合并解',
        constraint: '_ :: Maybe Int -> Maybe Int',
        detail: '把 a ~ Maybe Int、f ~ Maybe、b ~ Int 代回 (a -> f b)，推出空洞类型为 Maybe Int -> Maybe Int！',
      },
    ],
    candidates: [
      {
        id: 'traverse-id',
        code: 'id',
        typeSignature: 'a -> a  (特化为 Maybe Int -> Maybe Int)',
        isValid: true,
        evalResult: 'Just [1,2]',
        explanation: '填入 id 正是标准库中 sequenceA = traverse id 的精确定义！它将 [Maybe Int] 翻转为 Maybe [Int]，任一项为 Nothing 则整体短路为 Nothing。',
        ghciCode: 'traverse id [Just 1, Just 2]',
      },
      {
        id: 'traverse-fmap-ten',
        code: '(fmap (* 10))',
        typeSignature: 'Functor f => f Int -> f Int',
        isValid: true,
        evalResult: 'Just [10,20]',
        explanation: 'fmap (* 10) 在 f ~ Maybe 时实例化为 Maybe Int -> Maybe Int，边遍历翻转容器边把每个数值乘以 10。',
        ghciCode: 'traverse (fmap (* 10)) [Just 1, Just 2]',
      },
      {
        id: 'traverse-mul2-wrong',
        code: '(* 2)',
        typeSignature: 'Num a => a -> a',
        isValid: false,
        ghcError: `No instance for (Num (Maybe Int)) arising from a use of ‘*’
  Expected: Maybe Int -> Maybe Int
    Actual: Int -> Int`,
        explanation: '(* 2) 只能作用于裸数字 Int，不能直接作用于 Maybe Int；必须用 fmap (* 2) 提升进 Maybe 上下文。',
        ghciCode: ':t (* 2)',
      },
    ],
    defaultGhciTypeQuery: ':k Traversable',
  },
  {
    id: 'hole-foldr-cons',
    title: 'foldr 列表重构与变形空洞',
    conceptTag: 'Foldable · foldr 构造子替换',
    relatedTypeclass: 'Foldable',
    exprBefore: 'foldr ',
    exprAfter: ' [] [1, 2, 3] :: [Int]',
    holeDisplay: '_',
    fullTemplate: 'foldr _ [] [1, 2, 3] :: [Int]',
    inferredHoleType: 'Int -> [Int] -> [Int]',
    ghcHoleDiagnostic: `• Found hole: _ :: Int -> [Int] -> [Int]
• In the first argument of ‘foldr’, namely ‘_’
  In the expression: foldr _ [] ([1, 2, 3] :: [Int]) :: [Int]`,
    unificationSteps: [
      {
        step: 1,
        source: 'foldr',
        constraint: 'Foldable t => (a -> b -> b) -> b -> t a -> b',
        detail: 'foldr 的本质是把列表里的每个 (:) 替换成步进函数 f，把末尾 [] 替换成初始值 z。',
      },
      {
        step: 2,
        source: '[] 与 :: [Int]',
        constraint: 'b ~ [Int]',
        detail: '初始累加器为 []，最终结果标注为 [Int]，直接将结果类型变量 b 锁定为 [Int]。',
      },
      {
        step: 3,
        source: '[1, 2, 3]',
        constraint: 't ~ [],  a ~ Int',
        detail: '输入列表给出容器 t ~ [] 以及当前元素类型 a ~ Int。',
      },
      {
        step: 4,
        source: '合并解',
        constraint: '_ :: Int -> [Int] -> [Int]',
        detail: '代入 (a -> b -> b)，空洞接收当前元素 Int 与右侧已构建好的子列表 [Int]，返回新列表 [Int]。',
      },
    ],
    candidates: [
      {
        id: 'foldr-cons-op',
        code: '(:)',
        typeSignature: 'a -> [a] -> [a]',
        isValid: true,
        evalResult: '[1,2,3]',
        explanation: '把 (:) 换回 (:)、[] 换回 []，得到恒等重构 foldr (:) [] xs == xs —— 这是理解右折叠最深刻的代数恒等式。',
        ghciCode: 'foldr (:) [] ([1, 2, 3] :: [Int])',
      },
      {
        id: 'foldr-map-double',
        code: '(\\x acc -> x * 2 : acc)',
        typeSignature: 'Int -> [Int] -> [Int]',
        isValid: true,
        evalResult: '[2,4,6]',
        explanation: '展示如何用 foldr 实现 map (*2)：把每个元素翻倍后再压入右侧结果列表头部。',
        ghciCode: 'foldr (\\x acc -> x * 2 : acc) [] ([1, 2, 3] :: [Int])',
      },
      {
        id: 'foldr-filter-odd',
        code: '(\\x acc -> if odd x then x : acc else acc)',
        typeSignature: 'Int -> [Int] -> [Int]',
        isValid: true,
        evalResult: '[1,3]',
        explanation: '展示如何用 foldr 实现 filter odd：满足条件才保留元素，否则原样返回右侧累加列表 acc。',
        ghciCode: 'foldr (\\x acc -> if odd x then x : acc else acc) [] ([1, 2, 3] :: [Int])',
      },
      {
        id: 'foldr-plus-wrong',
        code: '(+)',
        typeSignature: 'Num a => a -> a -> a',
        isValid: false,
        ghcError: `Couldn't match expected type ‘[Int]’ with actual type ‘Int’
  Expected: Int -> [Int] -> [Int]
    Actual: Int -> Int -> Int`,
        explanation: '(+) 要求两个参数和返回值是同一种数值类型，无法把 Int 直接加到列表 [Int] 上。',
        ghciCode: ':t (+)',
      },
    ],
    defaultGhciTypeQuery: ':t foldr (:) [] ([1, 2, 3] :: [Int])',
  },
  {
    id: 'hole-lifta2-maybe',
    title: 'liftA2 语义融合提升空洞',
    conceptTag: 'Applicative · liftA2',
    relatedTypeclass: 'Applicative',
    exprBefore: 'liftA2 ',
    exprAfter: ' (Just 3) (Just 4) :: Maybe Int',
    holeDisplay: '_',
    fullTemplate: 'liftA2 _ (Just 3) (Just 4) :: Maybe Int',
    inferredHoleType: 'Int -> Int -> Int',
    ghcHoleDiagnostic: `• Found hole: _ :: Int -> Int -> Int
• In the first argument of ‘liftA2’, namely ‘_’
  In the expression: liftA2 _ (Just (3 :: Int)) (Just 4) :: Maybe Int`,
    unificationSteps: [
      {
        step: 1,
        source: 'liftA2',
        constraint: 'Applicative f => (a -> b -> c) -> f a -> f b -> f c',
        detail: '自 GHC 9.6 (base 4.18) 起 liftA2 已进入 Prelude 并成为 Applicative 的核心方法之一，可直接将二元纯函数提升至任意 Applicative。',
      },
      {
        step: 2,
        source: '(Just 3) 与 (Just 4)',
        constraint: 'f ~ Maybe,  a ~ Int,  b ~ Int',
        detail: '两个上下文参数共享容器构造子 f ~ Maybe，并分别携带数值参数 a ~ Int 与 b ~ Int。',
      },
      {
        step: 3,
        source: ':: Maybe Int',
        constraint: 'f c ~ Maybe Int  ⇒  c ~ Int',
        detail: '返回值标注 Maybe Int 与 f c 统一，解出最终输出类型 c ~ Int。',
      },
      {
        step: 4,
        source: '合并解',
        constraint: '_ :: Int -> Int -> Int',
        detail: '代入 (a -> b -> c) 得到 _ :: Int -> Int -> Int。对比 f <$> x <*> y，liftA2 在某些容器上还可避免构造中间函数闭包，性能更佳。',
      },
    ],
    candidates: [
      {
        id: 'lifta2-add',
        code: '(+)',
        typeSignature: 'Num a => a -> a -> a',
        isValid: true,
        evalResult: 'Just 7',
        explanation: 'liftA2 (+) (Just 3) (Just 4) 等价于 (+) <$> Just 3 <*> Just 4，但无需手动串联两个中缀运算符。',
        ghciCode: 'liftA2 (+) (Just 3) (Just 4)',
      },
      {
        id: 'lifta2-combine',
        code: '(\\x y -> x * 10 + y)',
        typeSignature: 'Int -> Int -> Int',
        isValid: true,
        evalResult: 'Just 34',
        explanation: '自定义二元纯函数将十位 3 与个位 4 拼合成 34，自动继承 Maybe 的 Nothing 传播行为。',
        ghciCode: 'liftA2 (\\x y -> x * 10 + y) (Just 3) (Just 4)',
      },
      {
        id: 'lifta2-sub',
        code: '(-)',
        typeSignature: 'Num a => a -> a -> a',
        isValid: true,
        evalResult: 'Just (-1)',
        explanation: '(-) 严格保持参数顺序：第一个参数 3 减去第二个参数 4 得到 Just (-1)。',
        ghciCode: 'liftA2 (-) (Just 3) (Just 4)',
      },
      {
        id: 'lifta2-show-wrong',
        code: 'show',
        typeSignature: 'Show a => a -> String',
        isValid: false,
        ghcError: `Couldn't match expected type ‘Int -> Int’
            with actual type ‘[Char]’
  Expected: Int -> Int -> Int
    Actual: Int -> String`,
        explanation: 'show 只接收 1 个参数且返回 String，既不满足二元函数元数要求，也不满足结果类型 Int。',
        ghciCode: ':t show',
      },
    ],
    defaultGhciTypeQuery: ':t liftA2 (+)',
  },
  {
    id: 'hole-kleisli-fish',
    title: 'Kleisli 鱼运算符 (>=>) 管道空洞',
    conceptTag: 'Monad · (>=>) Kleisli 复合',
    relatedTypeclass: 'Monad',
    exprBefore: '(safeHalf >=> ',
    exprAfter: ') 16 :: Maybe String',
    holeDisplay: '_',
    fullTemplate: '(safeHalf >=> _) 16 :: Maybe String',
    inferredHoleType: 'Int -> Maybe String',
    ghcHoleDiagnostic: `• Found hole: _ :: Int -> Maybe String
• In the second argument of ‘(>=>)’, namely ‘_’
  In the expression: (safeHalf >=> _) (16 :: Int) :: Maybe String`,
    unificationSteps: [
      {
        step: 1,
        source: '(>=>)',
        constraint: 'Monad m => (a -> m b) -> (b -> m c) -> a -> m c',
        detail: 'Kleisli 复合 (>=>) 从左到右拼接两个带单子效应的箭头，省去手写 lambda 与 (>>=) 样板。',
      },
      {
        step: 2,
        source: 'safeHalf :: Int -> Maybe Int',
        constraint: 'a ~ Int,  m ~ Maybe,  b ~ Int',
        detail: '左箭头 safeHalf 接收 Int 并返回 Maybe Int，将单子 m 锁定为 Maybe、中间值类型 b 锁定为 Int。',
      },
      {
        step: 3,
        source: '16 :: Int 与 :: Maybe String',
        constraint: 'm c ~ Maybe String  ⇒  c ~ String',
        detail: '整个管道应用到 16 后返回 Maybe String，因此最终输出类型 c 统一为 String。',
      },
      {
        step: 4,
        source: '合并解',
        constraint: '_ :: Int -> Maybe String',
        detail: '代回第二参数类型 (b -> m c)，推出空洞必须是一个从 Int 到 Maybe String 的 Kleisli 箭头。',
      },
    ],
    candidates: [
      {
        id: 'kleisli-pure-show',
        code: '(pure . show)',
        typeSignature: 'Applicative f => Int -> f String',
        isValid: true,
        evalResult: 'Just "8"',
        explanation: '先用 show 把 8 转为 "8"，再借 pure 提升进 Maybe 上下文，完美适配 Int -> Maybe String！',
        ghciCode: '(safeHalf >=> pure . show) 16',
      },
      {
        id: 'kleisli-guard-pos',
        code: '(\\n -> if n > 0 then Just ("ok:" ++ show n) else Nothing)',
        typeSignature: 'Int -> Maybe String',
        isValid: true,
        evalResult: 'Just "ok:8"',
        explanation: '展示真正的二段可失败效应管道：先 safeHalf 折半，再校验正数并格式化，任一步返回 Nothing 皆短路。',
        ghciCode: '(safeHalf >=> (\\n -> if n > 0 then Just ("ok:" ++ show n) else Nothing)) 16',
      },
      {
        id: 'kleisli-show-wrong',
        code: 'show',
        typeSignature: 'Show a => a -> String',
        isValid: false,
        ghcError: `Couldn't match type ‘[Char]’ with ‘Maybe String’
  Expected: Int -> Maybe String
    Actual: Int -> String`,
        explanation: 'show 返回纯 String 而非 Maybe String，必须用 pure . show 包装成 Kleisli 箭头才能接入 (>=>)。',
        ghciCode: ':t (>=>)',
      },
    ],
    defaultGhciTypeQuery: ':t (>=>)',
  },
  {
    id: 'hole-bimap-either',
    title: 'Bifunctor 双通道 Either 映射空洞',
    conceptTag: 'Bifunctor · bimap',
    relatedTypeclass: 'Bifunctor',
    exprBefore: 'bimap ',
    exprAfter: ' (* 2) (Left "timeout") :: Either Int Int',
    holeDisplay: '_',
    fullTemplate: 'bimap _ (* 2) (Left "timeout") :: Either Int Int',
    inferredHoleType: 'String -> Int',
    ghcHoleDiagnostic: `• Found hole: _ :: String -> Int
• In the first argument of ‘bimap’, namely ‘_’
  In the expression: bimap _ (* 2) (Left "timeout") :: Either Int Int`,
    unificationSteps: [
      {
        step: 1,
        source: 'bimap',
        constraint: 'Bifunctor p => (a -> b) -> (c -> d) -> p a c -> p b d',
        detail: 'bimap 同时对二元类型构造子 p 的左通道（第一参数）与右通道（第二参数）实施纯函数映射。',
      },
      {
        step: 2,
        source: 'Left "timeout"',
        constraint: 'p ~ Either,  a ~ String',
        detail: '输入值构造子 Left "timeout" 将双函子 p 锁定为 Either，且错误通道原类型 a 锁定为 String。',
      },
      {
        step: 3,
        source: '(* 2) 与 :: Either Int Int',
        constraint: 'c ~ Int,  d ~ Int,  b ~ Int',
        detail: '第二映射函数 (* 2) 确定右通道 Int -> Int，目标类型 Either Int Int 确定左通道目标类型 b ~ Int。',
      },
      {
        step: 4,
        source: '合并解',
        constraint: '_ :: String -> Int',
        detail: '代回左通道函数签名 (a -> b)，推出空洞类型为 String -> Int！',
      },
    ],
    candidates: [
      {
        id: 'bimap-length',
        code: 'length',
        typeSignature: 'Foldable t => t a -> Int  (特化为 String -> Int)',
        isValid: true,
        evalResult: 'Left 7',
        explanation: 'length 将 Left 中的错误消息 "timeout" 映射为其长度 7，而右侧 (* 2) 因构造子为 Left 不会被触发。',
        ghciCode: 'bimap length (* 2) (Left "timeout")',
      },
      {
        id: 'bimap-const-code',
        code: '(const 504)',
        typeSignature: 'b -> Int  (特化为 String -> Int)',
        isValid: true,
        evalResult: 'Left 504',
        explanation: '工程常见用法：把文本错误统一映射为标准化 HTTP 错误码 504，右支业务值保持不变。',
        ghciCode: 'bimap (const 504) (* 2) (Left "timeout")',
      },
      {
        id: 'bimap-reverse-wrong',
        code: 'reverse',
        typeSignature: '[a] -> [a]  (特化为 String -> String)',
        isValid: false,
        ghcError: `Couldn't match type ‘[Char]’ with ‘Int’
  Expected: String -> Int
    Actual: String -> String`,
        explanation: 'reverse 返回 String，与目标类型标注 Either Int Int 所要求的左通道结果 Int 冲突。',
        ghciCode: ':t bimap',
      },
    ],
    defaultGhciTypeQuery: ':t bimap',
  },
  {
    id: 'hole-state-modify',
    title: 'MonadState 状态演进空洞',
    conceptTag: 'MonadState · state / modify',
    relatedTypeclass: 'MonadState',
    exprBefore: 'runState (state ',
    exprAfter: ') 10 :: (String, Int)',
    holeDisplay: '_',
    fullTemplate: 'runState (state _) 10 :: (String, Int)',
    inferredHoleType: 'Int -> (String, Int)',
    ghcHoleDiagnostic: `• Found hole: _ :: Int -> (String, Int)
• In the first argument of ‘state’, namely ‘_’
  In the expression: runState (state _) (10 :: Int) :: (String, Int)`,
    unificationSteps: [
      {
        step: 1,
        source: 'state',
        constraint: 'MonadState s m => (s -> (a, s)) -> m a',
        detail: 'state 是 MonadState 的通用构造原语：接收纯状态转换函数 (s -> (a, s))，包装为单子动作 m a。',
      },
      {
        step: 2,
        source: 'runState ... 10',
        constraint: 'm ~ State s,  s ~ Int',
        detail: '初始状态参数 10 与 runState 将状态类型 s 统一为 Int。',
      },
      {
        step: 3,
        source: ':: (String, Int)',
        constraint: '(a, s) ~ (String, Int)  ⇒  a ~ String',
        detail: '最终元组标注 (String, Int) 将返回值类型 a 统一为 String。',
      },
      {
        step: 4,
        source: '合并解',
        constraint: '_ :: Int -> (String, Int)',
        detail: '代回 (s -> (a, s))，空洞接收旧状态 Int，同时产出日志/返回值 String 与新状态 Int。',
      },
    ],
    candidates: [
      {
        id: 'state-inc-show',
        code: '(\\s -> ("old=" ++ show s, s + 1))',
        typeSignature: 'Int -> (String, Int)',
        isValid: true,
        evalResult: '("old=10", 11)',
        explanation: '经典“先读旧态格式化返回、同时把状态加 1”原子纯步进函数，一步同时完成读、返回与状态更新！',
        ghciCode: 'runState (state (\\s -> ("old=" ++ show s, s + 1))) 10',
      },
      {
        id: 'state-double-tag',
        code: '(\\s -> (show (s * 2), s * 2))',
        typeSignature: 'Int -> (String, Int)',
        isValid: true,
        evalResult: '("20", 20)',
        explanation: '将状态翻倍后既作为新状态保留，又转为字符串作为本步返回值输出。',
        ghciCode: 'runState (state (\\s -> (show (s * 2), s * 2))) 10',
      },
      {
        id: 'state-plain-show-wrong',
        code: 'show',
        typeSignature: 'Show a => a -> String',
        isValid: false,
        ghcError: `Couldn't match type ‘[Char]’ with ‘(String, Int)’
  Expected: Int -> (String, Int)
    Actual: Int -> String`,
        explanation: 'show 只返回 String 却漏掉了更新后的新状态 s；state 原语要求必须返回 (返回值, 新状态) 二元组。',
        ghciCode: ':t state',
      },
    ],
    defaultGhciTypeQuery: ':t state',
  },
  {
    id: 'hole-contramap-or-comonad',
    title: 'Foldable × Monoid 同态归约空洞',
    conceptTag: 'Foldable · foldMap 幺半群映射',
    relatedTypeclass: 'Monoid',
    exprBefore: 'getSum (foldMap ',
    exprAfter: ' ["hi", "haskell", "!"]) :: Int',
    holeDisplay: '_',
    fullTemplate: 'getSum (foldMap _ ["hi", "haskell", "!"]) :: Int',
    inferredHoleType: 'String -> Sum Int',
    ghcHoleDiagnostic: `• Found hole: _ :: String -> Sum Int
• In the first argument of ‘foldMap’, namely ‘_’
  In the expression: getSum (foldMap _ ["hi", "haskell", "!"]) :: Int`,
    unificationSteps: [
      {
        step: 1,
        source: 'foldMap',
        constraint: '(Foldable t, Monoid m) => (a -> m) -> t a -> m',
        detail: 'foldMap 把每个元素映射到某个 Monoid m，再用 (<>) 与 mempty 自动汇总整张容器。',
      },
      {
        step: 2,
        source: '["hi", "haskell", "!"]',
        constraint: 't ~ [],  a ~ String',
        detail: '输入字符串列表将容器锁定为 []，单元素类型 a 锁定为 String。',
      },
      {
        step: 3,
        source: 'getSum (...) :: Int',
        constraint: 'getSum :: Sum Int -> Int  ⇒  m ~ Sum Int',
        detail: '外层解包器 getSum 与目标类型 Int 将中间幺半群 m 精确锁定为加法幺半群 Sum Int。',
      },
      {
        step: 4,
        source: '合并解',
        constraint: '_ :: String -> Sum Int',
        detail: '代入 (a -> m)，空洞必须将每个 String 映射为一个可累加的 Sum Int！',
      },
    ],
    candidates: [
      {
        id: 'foldmap-sum-length',
        code: '(Sum . length)',
        typeSignature: 'Foldable t => t a -> Sum Int  (特化为 String -> Sum Int)',
        isValid: true,
        evalResult: '10',
        explanation: 'Sum . length 先测出每段字符串长度（2, 7, 1），再套上零开销 newtype Sum 借 Monoid 累加出总字符数 10！',
        ghciCode: 'getSum (foldMap (Sum . length) ["hi", "haskell", "!"])',
      },
      {
        id: 'foldmap-count-one',
        code: '(const (Sum 1))',
        typeSignature: 'a -> Sum Int',
        isValid: true,
        evalResult: '3',
        explanation: '把每个元素映射为 Sum 1，一行重现了 Foldable 的元素计数 length 函数！',
        ghciCode: 'getSum (foldMap (const (Sum 1)) ["hi", "haskell", "!"])',
      },
      {
        id: 'foldmap-length-wrong',
        code: 'length',
        typeSignature: 'Foldable t => t a -> Int',
        isValid: false,
        ghcError: `Couldn't match type ‘Int’ with ‘Sum Int’
  Expected: String -> Sum Int
    Actual: String -> Int`,
        explanation: 'Int 本身没有唯一的 Monoid 实例（加法 0 还是乘法 1？），因此必须显式包装为 Sum Int（或 Product Int）。',
        ghciCode: ':t foldMap',
      },
    ],
    defaultGhciTypeQuery: ':t foldMap',
  },
];

function exportTypeclassGraph() {
  const mod = loadTsDataModule('src/data/typeclassGraphData.ts');

  const nodes = structuredClone(mod.typeclassNodes).map((n) => {
    const meta = NODE_LAYOUT_AND_META[n.id];
    if (!meta) throw new Error(`Missing layout metadata for base node ${n.id}`);
    const updated = {
      ...n,
      x: meta.x,
      y: meta.y,
      zhSubtitle: meta.zhSubtitle,
      categoryBridge: meta.categoryBridge,
    };
    if (n.id === 'Functor') {
      updated.subclasses = Array.from(new Set([...n.subclasses, 'Comonad']));
    }
    if (n.id === 'Monad') {
      updated.subclasses = Array.from(new Set([...n.subclasses, 'MonadIO', 'MonadReader', 'MonadState']));
      updated.companions = Array.from(new Set([...(n.companions || []), 'MonadTrans', 'Comonad']));
    }
    if (n.id === 'Arrow') {
      updated.companions = Array.from(new Set([...(n.companions || []), 'Profunctor']));
    }
    return updated;
  });
  nodes.push(...NEW_TYPECLASS_NODES);

  const typedHoles = structuredClone(mod.typedHolePuzzles).map((h) => {
    if (!h.relatedTypeclass) {
      if (h.id === 'hole-zipwith') return { ...h, relatedTypeclass: 'Applicative' };
      if (h.id === 'hole-filter') return { ...h, relatedTypeclass: 'Foldable' };
      return { ...h, relatedTypeclass: 'Functor' };
    }
    return h;
  });
  typedHoles.push(...NEW_TYPED_HOLES);

  writeJson('typeclass_graph.json', {
    clusters: SPACIOUS_CLUSTERS,
    nodes,
    edges: CLEAN_TYPECLASS_EDGES,
    typedHoles,
  });

  return {
    clusters: SPACIOUS_CLUSTERS.length,
    nodes: nodes.length,
    edges: CLEAN_TYPECLASS_EDGES.length,
    typedHoles: typedHoles.length,
  };
}

// ============================================================================
// 5. Export & Enrich Hackage Signatures (27 base + 18 new = 45) -> hackage_signatures.json
// ============================================================================
const BASE_SIGNATURE_EXAMPLES = {
  'prelude-map': {
    exampleUsage: 'map (* 2) [1, 2, 3, 4]',
    expectedOutput: '[2, 4, 6, 8]',
  },
  'prelude-filter': {
    exampleUsage: 'filter even [1..8]',
    expectedOutput: '[2, 4, 6, 8]',
  },
  'prelude-compose': {
    exampleUsage: '(negate . (* 3)) 5',
    expectedOutput: '-15',
  },
  'prelude-apply': {
    exampleUsage: 'sum $ filter (> 5) [2, 6, 9, 3]',
    expectedOutput: '15',
  },
  'foldable-foldr': {
    exampleUsage: 'foldr (:) [4, 5] [1, 2, 3]',
    expectedOutput: '[1, 2, 3, 4, 5]',
  },
  'foldable-foldl': {
    exampleUsage: 'foldl (-) 10 [1, 2, 3]',
    expectedOutput: '4  -- ((10 - 1) - 2) - 3',
  },
  'foldable-foldl-strict': {
    exampleUsage: "foldl' (+) 0 [1..1000]",
    expectedOutput: '500500  -- O(1) 常数堆空间',
  },
  'foldable-foldr1': {
    exampleUsage: 'foldr1 max [3, 9, 4, 7]',
    expectedOutput: '9',
  },
  'foldable-foldl1': {
    exampleUsage: 'foldl1 (-) [10, 3, 2]',
    expectedOutput: '5  -- (10 - 3) - 2',
  },
  'list-scanl': {
    exampleUsage: 'scanl (+) 0 [1, 2, 3, 4]',
    expectedOutput: '[0, 1, 3, 6, 10]',
  },
  'list-scanr': {
    exampleUsage: 'scanr (+) 0 [1, 2, 3, 4]',
    expectedOutput: '[10, 9, 7, 4, 0]',
  },
  'maybe-combinators': {
    exampleUsage: '(maybe 0 (* 2) (Just 6), fromMaybe 99 Nothing)',
    expectedOutput: '(12, 99)',
  },
  'either-combinator': {
    exampleUsage: 'either length (* 10) (Right 4)',
    expectedOutput: '40',
  },
  'typeclass-functor': {
    exampleUsage: '(+ 3) <$> Just 7',
    expectedOutput: 'Just 10',
  },
  'typeclass-applicative': {
    exampleUsage: '(+) <$> Just 3 <*> Just 4',
    expectedOutput: 'Just 7',
  },
  'typeclass-semigroup': {
    exampleUsage: '"Haskell" <> " " <> "9.x"',
    expectedOutput: '"Haskell 9.x"',
  },
  'typeclass-monoid': {
    exampleUsage: 'mconcat [[1, 2], mempty, [3, 4]]',
    expectedOutput: '[1, 2, 3, 4]',
  },
  'typeclass-monad': {
    exampleUsage: 'Just 8 >>= (\\x -> if even x then Just (x `div` 2) else Nothing)',
    expectedOutput: 'Just 4',
  },
  'typeclass-monadfail': {
    exampleUsage: 'do { Just x <- Just Nothing; pure x } :: Maybe Int',
    expectedOutput: 'Nothing',
  },
  'monad-join': {
    exampleUsage: '(join (Just (Just 42)), join [[1, 2], [3]])',
    expectedOutput: '(Just 42, [1, 2, 3])',
  },
  'monad-liftm': {
    exampleUsage: 'liftM (+ 1) (Just 9)',
    expectedOutput: 'Just 10',
  },
  'monad-filterm': {
    exampleUsage: 'filterM (const [True, False]) [1, 2]',
    expectedOutput: '[[1, 2], [1], [2], []]',
  },
  'monad-foldm': {
    exampleUsage: 'foldM (\\acc x -> if x == 0 then Nothing else Just (acc + x)) 0 [1, 2, 3]',
    expectedOutput: 'Just 6',
  },
  'monad-kleisli': {
    exampleUsage: 'let safeDiv2 n = if even n then Just (n `div` 2) else Nothing in (safeDiv2 >=> safeDiv2) 12',
    expectedOutput: 'Just 3',
  },
  'trans-writer': {
    exampleUsage: 'runWriter (tell ["step1"] >> tell ["step2"] >> pure 42)',
    expectedOutput: '(42, ["step1", "step2"])',
  },
  'trans-reader': {
    exampleUsage: 'runReader (do a <- ask; b <- local (+ 5) ask; pure (a, b)) 10',
    expectedOutput: '(10, 15)',
  },
  'trans-state': {
    exampleUsage: 'runState (modify (+ 3) >> gets (* 2)) 4',
    expectedOutput: '(14, 7)',
  },
};

const NEW_HACKAGE_SIGNATURES = [
  {
    id: 'traversable-traverse',
    name: 'traverse',
    module: 'Data.Traversable / Prelude',
    signature: 'traverse :: (Traversable t, Applicative f) => (a -> f b) -> t a -> f (t b)',
    hackageUrl: 'https://hackage.haskell.org/package/base/docs/Data-Traversable.html',
    category: 'foldable',
    summary: '用带 Applicative 效应的函数自左向右保序映射容器每个元素，并将内外两层上下文翻转为 f (t b)，是批量校验、批量异步请求与安全解析的瑞士军刀。',
    exampleUsage: 'traverse (\\x -> if x > 0 then Just (x * 10) else Nothing) [1, 2, 3]',
    expectedOutput: 'Just [10, 20, 30]',
  },
  {
    id: 'traversable-sequencea',
    name: 'sequenceA',
    module: 'Data.Traversable / Prelude',
    signature: 'sequenceA :: (Traversable t, Applicative f) => t (f a) -> f (t a)',
    hackageUrl: 'https://hackage.haskell.org/package/base/docs/Data-Traversable.html',
    category: 'foldable',
    summary: '等价于 traverse id：把“装着效应的容器”翻转为“装着容器的效应”（如 [Maybe a] -> Maybe [a] 或 [IO a] -> IO [a]）。',
    exampleUsage: '(sequenceA [Just 1, Just 2], sequenceA [Just 1, Nothing])',
    expectedOutput: '(Just [1, 2], Nothing)',
  },
  {
    id: 'foldable-foldmap',
    name: 'foldMap',
    module: 'Data.Foldable / Prelude',
    signature: 'foldMap :: (Foldable t, Monoid m) => (a -> m) -> t a -> m',
    hackageUrl: 'https://hackage.haskell.org/package/base/docs/Data-Foldable.html',
    category: 'foldable',
    summary: '将容器 t 中的每个元素先映射进某个 Monoid m，再以 (<>) 与 mempty 归约为单一结果，是自定义二叉树等容器实现 Foldable 最简洁的最小定义。',
    exampleUsage: 'getSum (foldMap (Sum . length) ["hi", "haskell"])',
    expectedOutput: '9',
  },
  {
    id: 'function-fix',
    name: 'fix',
    module: 'Data.Function',
    signature: 'fix :: (a -> a) -> a',
    hackageUrl: 'https://hackage.haskell.org/package/base/docs/Data-Function.html',
    category: 'function',
    summary: '不动点组合子（Y-Combinator 在惰性语言中的直接实现）：fix f = let x = f x in x，可用于无名递归、惰性打结（Tying the Knot）与循环数据结构构造。',
    exampleUsage: 'fix (\\rec n -> if n == 0 then 1 else n * rec (n - 1)) 5',
    expectedOutput: '120',
  },
  {
    id: 'prelude-const',
    name: 'const',
    module: 'Data.Function / Prelude',
    signature: 'const :: a -> b -> a',
    hackageUrl: 'https://hackage.haskell.org/package/base/docs/Data-Function.html',
    category: 'function',
    summary: '常函数组合子（SKI 中的 K-组合子）：接收两个参数并永远返回第一个参数、忽略第二个参数（惰性下完全不求值第二参数）。',
    exampleUsage: 'map (const 0) [10, 20, 30]',
    expectedOutput: '[0, 0, 0]',
  },
  {
    id: 'prelude-flip',
    name: 'flip',
    module: 'Data.Function / Prelude',
    signature: 'flip :: (a -> b -> c) -> b -> a -> c',
    hackageUrl: 'https://hackage.haskell.org/package/base/docs/Data-Function.html',
    category: 'function',
    summary: '交换二元函数前两个参数的位置，常配合部分应用与高阶管道调整参数槽位顺序（如 flip (:) 或 flip div 2）。',
    exampleUsage: 'map (flip (-) 3) [10, 20, 30]',
    expectedOutput: '[7, 17, 27]',
  },
  {
    id: 'function-on',
    name: 'on',
    module: 'Data.Function',
    signature: 'on :: (b -> b -> c) -> (a -> b) -> a -> a -> c',
    hackageUrl: 'https://hackage.haskell.org/package/base/docs/Data-Function.html',
    category: 'function',
    summary: '按投影字段比较或合并两个值：(f `on` g) x y = f (g x) (g y)，搭配 sortBy (compare `on` snd) 或 groupBy ((==) `on` fst) 极为优雅。',
    exampleUsage: '((==) `on` length) "cat" "dog"',
    expectedOutput: 'True',
  },
  {
    id: 'function-revapply',
    name: '(&)',
    module: 'Data.Function',
    signature: '(&) :: a -> (a -> b) -> b',
    hackageUrl: 'https://hackage.haskell.org/package/base/docs/Data-Function.html',
    category: 'function',
    summary: '反向函数应用运算符（infixl 1 &），等价于 flip ($)。允许像 Unix 管道或 Lens 链式更新一样从左向右喂入数据。',
    exampleUsage: '[1, 2, 3] & map (* 2) & sum',
    expectedOutput: '12',
  },
  {
    id: 'functor-flipped-fmap',
    name: '(<&>)',
    module: 'Data.Functor',
    signature: '(<&>) :: Functor f => f a -> (a -> b) -> f b',
    hackageUrl: 'https://hackage.haskell.org/package/base/docs/Data-Functor.html',
    category: 'typeclass',
    summary: '参数翻转版的 fmap（infixl 1 <&>），即 flip fmap。当先写出上下文表达式、后接大段 lambda 映射体时，比 (<$>) 更符合从左到右的阅读流。',
    exampleUsage: 'Just 21 <&> (* 2)',
    expectedOutput: 'Just 42',
  },
  {
    id: 'applicative-lifta2',
    name: 'liftA2',
    module: 'Control.Applicative / Prelude',
    signature: 'liftA2 :: Applicative f => (a -> b -> c) -> f a -> f b -> f c',
    hackageUrl: 'https://hackage.haskell.org/package/base/docs/Control-Applicative.html',
    category: 'typeclass',
    summary: '自 GHC 9.6 (base 4.18) 起由 Prelude 直接导出的 Applicative 核心方法，将二元纯函数直接提升进上下文，既简洁又常能避免中间闭包分配。',
    exampleUsage: 'liftA2 (,) [1, 2] ["a", "b"]',
    expectedOutput: '[(1,"a"),(1,"b"),(2,"a"),(2,"b")]',
  },
  {
    id: 'monad-guard',
    name: 'guard',
    module: 'Control.Monad',
    signature: 'guard :: Alternative f => Bool -> f ()',
    hackageUrl: 'https://hackage.haskell.org/package/base/docs/Control-Monad.html',
    category: 'monad',
    summary: '条件剪枝守卫：条件为 True 时返回 pure () 放行后续计算，为 False 时返回 empty（Maybe 的 Nothing、列表的 []）立即终止当前分支。',
    exampleUsage: 'do { x <- [1..6]; guard (even x); pure (x * x) }',
    expectedOutput: '[4, 16, 36]',
  },
  {
    id: 'monad-when-unless',
    name: 'when / unless',
    module: 'Control.Monad',
    signature: 'when   :: Applicative f => Bool -> f () -> f ()\nunless :: Applicative f => Bool -> f () -> f ()',
    hackageUrl: 'https://hackage.haskell.org/package/base/docs/Control-Monad.html',
    category: 'monad',
    summary: '条件执行返回 () 的副作用/状态动作：when 在条件为 True 时执行否则返回 pure ()，unless 反之；消除 do 块中冗长的 if cond then act else pure ()。',
    exampleUsage: 'execState (when True (modify (+ 5)) >> unless True (modify (+ 99))) 10',
    expectedOutput: '15',
  },
  {
    id: 'trans-lift',
    name: 'lift',
    module: 'Control.Monad.Trans.Class',
    signature: 'lift :: (MonadTrans t, Monad m) => m a -> t m a',
    hackageUrl: 'https://hackage.haskell.org/package/transformers/docs/Control-Monad-Trans-Class.html',
    category: 'monad',
    summary: 'Monad Transformer 核心提升算子，将紧邻内层单子 m 的计算无损提升恰好一层进入外层变换器栈 t m。',
    exampleUsage: 'runReaderT (lift (Just 42)) "config"',
    expectedOutput: 'Just 42',
  },
  {
    id: 'monadio-liftio',
    name: 'liftIO',
    module: 'Control.Monad.IO.Class',
    signature: 'liftIO :: MonadIO m => IO a -> m a',
    hackageUrl: 'https://hackage.haskell.org/package/base/docs/Control-Monad-IO-Class.html',
    category: 'monad',
    summary: '跨越任意深度的 Monad Transformer 栈，一步直达底层将 IO a 提升到当前业务单子 m 中执行。',
    exampleUsage: 'runReaderT (liftIO (pure "hello")) ()',
    expectedOutput: '"hello"  -- 在 IO 上下文中执行',
  },
  {
    id: 'bifunctor-bimap',
    name: 'bimap',
    module: 'Data.Bifunctor',
    signature: 'bimap :: Bifunctor p => (a -> b) -> (c -> d) -> p a c -> p b d',
    hackageUrl: 'https://hackage.haskell.org/package/base/docs/Data-Bifunctor.html',
    category: 'typeclass',
    summary: '同时对双参数容器（如二元组 (a, c) 或 Either a c）的两个协变槽位施加纯函数转换；配套单侧转换器为 first 与 second。',
    exampleUsage: '(bimap (+ 1) (* 10) (3, 4), bimap length (* 2) (Left "err"))',
    expectedOutput: '((4, 40), Left 3)',
  },
  {
    id: 'profunctor-dimap',
    name: 'dimap',
    module: 'Data.Profunctor',
    signature: 'dimap :: Profunctor p => (a -> b) -> (c -> d) -> p b c -> p a d',
    hackageUrl: 'https://hackage.haskell.org/package/profunctors/docs/Data-Profunctor.html',
    category: 'typeclass',
    summary: 'Profunctor 核心双端适配算子：第一参数逆变预处理输入，第二参数协变后处理输出；在纯函数 (->) 上即 dimap pre post f = post . f . pre。',
    exampleUsage: 'dimap length (* 2) (+ 1) "haskell"',
    expectedOutput: '16  -- (7 + 1) * 2',
  },
  {
    id: 'comonad-extract-extend',
    name: 'extract / extend',
    module: 'Control.Comonad',
    signature: 'extract :: Comonad w => w a -> a\nextend  :: Comonad w => (w a -> b) -> w a -> w b',
    hackageUrl: 'https://hackage.haskell.org/package/comonad/docs/Control-Comonad.html',
    category: 'typeclass',
    summary: 'Monad 的范畴对偶原语：extract 从非空聚焦上下文中必然取出当前值，extend 将依赖局部邻域上下文的函数广播到整个结构的每个位置。',
    exampleUsage: 'extract (10 :| [20, 30])',
    expectedOutput: '10',
  },
  {
    id: 'stm-atomically',
    name: 'atomically / retry',
    module: 'Control.Concurrent.STM',
    signature: 'atomically :: STM a -> IO a\nretry      :: STM a',
    hackageUrl: 'https://hackage.haskell.org/package/stm/docs/Control-Concurrent-STM.html',
    category: 'monad',
    summary: '软件事务内存（STM）核心入口：atomically 以无锁乐观事务把组合后的 STM 动作原子提交至 IO；retry 在前置条件未满足时挂起线程直至相关 TVar 变化自动唤醒。',
    exampleUsage: 'atomically (do { v <- newTVar 10; modifyTVar\' v (+ 5); readTVar v })',
    expectedOutput: '15  -- 在 IO 中原子提交',
  },
];

function exportHackageSignatures() {
  const mod = loadTsDataModule('src/data/hackageSignatures.ts');
  const enrichedBase = structuredClone(mod.hackageSignatures).map((sig) => {
    const ex = BASE_SIGNATURE_EXAMPLES[sig.id];
    if (!ex) throw new Error(`Missing exampleUsage/expectedOutput for base signature ${sig.id}`);
    return {
      ...sig,
      exampleUsage: ex.exampleUsage,
      expectedOutput: ex.expectedOutput,
    };
  });
  const allSigs = [...enrichedBase, ...NEW_HACKAGE_SIGNATURES];
  writeJson('hackage_signatures.json', allSigs);
  return allSigs.length;
}

// ============================================================================
// 6. Copy static Hackage full index & Manim MP4 media files (NO H-99, NO JS!)
// ============================================================================
function copyStaticAssets() {
  fs.copyFileSync(
    path.join(SOURCE_ROOT, 'public/data/hackage-index.json'),
    path.join(DATA_OUT_DIR, 'hackage_index.json'),
  );

  const mp4Files = ['fold_reduction.mp4', 'functor_applicative_monad.mp4', 'zipper_navigation.mp4'];
  for (const f of mp4Files) {
    fs.copyFileSync(
      path.join(SOURCE_ROOT, 'public/animations', f),
      path.join(MEDIA_OUT_DIR, f),
    );
  }
  return mp4Files.length;
}

// ============================================================================
// Execute pipeline
// ============================================================================
const chapterCount = exportChapters();
const knowledgeCount = exportChapterKnowledge();
const reductionCount = exportReductionScenarios();
const typeclassStats = exportTypeclassGraph();
const hackageSigCount = exportHackageSignatures();
const mediaCount = copyStaticAssets();

// Report standalone curated datasets as well
const fpPatternsCount = JSON.parse(fs.readFileSync(path.join(DATA_OUT_DIR, 'fp_patterns.json'), 'utf8')).length;
const flashcardsCount = JSON.parse(fs.readFileSync(path.join(DATA_OUT_DIR, 'flashcards.json'), 'utf8')).length;
const animationsCount = JSON.parse(fs.readFileSync(path.join(DATA_OUT_DIR, 'animations_manifest.json'), 'utf8')).length;

console.log(JSON.stringify({
  chapters: chapterCount,
  chapter_knowledge: knowledgeCount,
  reduction_scenarios: reductionCount,
  typeclass_graph: typeclassStats,
  hackage_signatures: hackageSigCount,
  fp_patterns: fpPatternsCount,
  flashcards: flashcardsCount,
  animations_manifest: animationsCount,
  media_mp4_copied: mediaCount,
}, null, 2));
