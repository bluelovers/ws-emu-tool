import type { CheatEntry, CheatTable, IEntryQuery } from './cheat-table';
import { stripDescriptionQuote } from './text/description';
import { buildZhTextPattern, compileZhRegExp } from './regexp/zh-regexp';

/**
 * 路徑萬用步驟字面值：`*` 匹配單層、`**` 跳過 0..maxDepth 層
 * Path wildcard literals: `*` matches one level, `**` skips 0..maxDepth levels
 */
export type IPathWildcard = '*' | '**';

/**
 * 路徑條件步驟：各欄位彼此為 AND 關係，text 與 re 互斥
 * Path condition step: fields are combined with AND; text and re are mutually exclusive
 */
export interface IPathConditionStep
{
	/** 描述完全比對（字面值，魔術字元自動逸出） / Exact description match (literal, metacharacters escaped automatically) */
	text?: string,
	/** 描述正則（字串以異體字相容模式建構） / Description regexp (strings built with CJK variant-compat mode) */
	re?: string | RegExp,
	/** 位址完全比對 / Exact address match */
	addr?: string | number,
	/** 自訂 predicate，回傳真值匹配 / Custom predicate; truthy return matches */
	fn?: (entry: CheatEntry, description: string) => unknown,
}

/**
 * 路徑萬用步驟（僅可含 wildcard 鍵）
 * Path wildcard step (may only contain the wildcard key)
 */
export interface IPathWildcardStep
{
	/** 萬用形式 / Wildcard kind */
	wildcard: IPathWildcard,
	text?: never,
	re?: never,
	addr?: never,
	fn?: never,
}

/**
 * 路徑步驟：字面萬用、明示萬用或條件物件
 * Path step: literal wildcard, explicit wildcard, or condition object
 */
export type IPathStep = IPathWildcard | IPathWildcardStep | IPathConditionStep;

/**
 * 路徑查詢：steps 為有序步驟，maxDepth 為 `**` 的最大跳層數（預設 2）
 * Path query: ordered steps, with maxDepth as the maximum skip depth for `**` (default 2)
 */
export interface IPathQuery
{
	/** 有序路徑步驟 / Ordered path steps */
	steps: IPathStep[],
	/** `**` 的最大跳層數（預設 2） / Maximum skip depth for `**` (default 2) */
	maxDepth?: number,
}

/**
 * 路徑單一步驟的匹配紀錄
 * Match record of a single path step
 */
export interface IPathStepMatch
{
	/** 步驟序號（1-based） / Step number (1-based) */
	index: number,
	/** 錨點條目（上一步選中的條目；根層為 undefined） / Anchor entry selected by the previous step (undefined at the root) */
	parent?: CheatEntry,
	/** 該步驟選中的條目（`**` 跳 0 層時為錨點本身） / Entry selected by this step (the anchor itself when `**` skips 0 levels) */
	entry?: CheatEntry,
	/** 描述（`**` 步驟固定為哨兵值） / Description (sentinel value for `**` steps) */
	description: string,
	/** 萬用步驟類型（僅 `*` 與 `**`） / Wildcard kind (only for `*` and `**` steps) */
	wildcard?: IPathWildcard,
	/** 該步驟的候選總數（僅 `*` 與條件步驟） / Candidate count of this step (only for `*` and condition steps) */
	matched?: number,
}

/**
 * 一條完整路徑的匹配結果
 * Match result of one complete path
 */
export interface IPathMatch
{
	/** 路徑深度（步驟數） / Path depth (number of steps) */
	depth: number,
	/** 逐步匹配紀錄 / Per-step match records */
	path: IPathStepMatch[],
	/** 各步驟選中的條目（萬用跳層步驟不佔位） / Entries selected by each step (wildcard skip steps do not occupy a slot) */
	records: CheatEntry[],
	/** 最終選中的條目 / Final selected entry */
	record: CheatEntry,
}

/**
 * 路徑查詢失敗結果
 * Failed path query result
 */
export interface IPathQueryFailure
{
	/** 是否成功 / Whether the query succeeded */
	success: false,
	/** 錯誤訊息 / Error message */
	error: string,
	/** 錯誤代碼 / Error code */
	error_code: 'INVALID_PARAMS' | 'NOT_FOUND' | 'FN_ERROR',
	/** 失敗時保留的最深部分路徑（驗證錯誤為空陣列） / Deepest partial path retained on failure (empty array for validation errors) */
	path: IPathStepMatch[],
}

/**
 * 單一路徑查詢結果（對應 CE get_record_by_path）
 * Single path query result (mirrors CE get_record_by_path)
 */
export type IPathQueryResult = ({ success: true } & IPathMatch) | IPathQueryFailure;

/**
 * 全部路徑查詢結果（對應 CE get_record_by_path_all；無匹配時 success=true、total=0）
 * All-paths query result (mirrors CE get_record_by_path_all; success=true with total=0 when nothing matches)
 */
export type IPathQueryAllResult = { success: true, total: number, results: IPathMatch[] } | IPathQueryFailure;

/**
 * `**` 步驟在 path 紀錄中的描述哨兵值
 * Sentinel description recorded for `**` steps
 */
const PATH_STEP_WILDCARD_DESCRIPTION = '**';

/** 正規化後的萬用步驟 / Normalized wildcard step */
interface INormWildcardStep
{
	kind: 'wildcard',
	wildcard: IPathWildcard,
}

/** 正規化後的條件步驟（text 已轉為錨定正則） / Normalized condition step (text converted to an anchored regexp) */
interface INormConditionStep
{
	kind: 'condition',
	re?: RegExp,
	addr?: string | number,
	fn?: IPathConditionStep['fn'],
}

type INormStep = INormWildcardStep | INormConditionStep;

type INormalizeResult =
	| { ok: true, steps: INormStep[], maxDepth: number }
	| { ok: false, error: string }

/**
 * 路徑查詢標準化與入場驗證：統一步驟形式、預先編譯正則，並檢查萬用配置規則
 * （`**` 不得收尾、其後僅可接條件步驟；各條件欄位互斥關係同 Lua 版 rp_normalize_path）
 *
 * Normalize and validate a path query: unify step forms, pre-compile regexps, and check
 * wildcard layout rules (`**` must not end the path and may only be followed by condition steps;
 * condition field exclusivity mirrors the Lua rp_normalize_path)
 *
 * @param query - 路徑查詢 / Path query
 * @returns 成功回傳正規化步驟與 maxDepth；失敗回傳錯誤訊息（error_code 一律 INVALID_PARAMS）
 */
export function normalizePathQuery(query: IPathQuery): INormalizeResult
{
	if (query === null || query === undefined || !Array.isArray(query.steps) || query.steps.length === 0)
	{
		return { ok: false, error: 'steps must be a non-empty array' }
	}

	const maxDepth = query.maxDepth ?? 2;
	if (typeof maxDepth !== 'number' || !Number.isInteger(maxDepth) || maxDepth < 0)
	{
		return { ok: false, error: 'maxDepth must be a non-negative integer' }
	}

	const steps: INormStep[] = [];

	for (let i = 0; i < query.steps.length; i++)
	{
		const step = query.steps[i];
		const at = i + 1;

		if (step === '*' || step === '**')
		{
			steps.push({ kind: 'wildcard', wildcard: step });
			continue
		}

		if (typeof step !== 'object' || step === null || Array.isArray(step))
		{
			return { ok: false, error: `steps[${at}] must be an object, * / ** or { text = ... } / { wildcard = ... }` }
		}

		const raw = step as Record<string, unknown>;

		if (raw['parentId'] !== undefined)
		{
			return { ok: false, error: 'parentId is set by the path' }
		}
		if (raw['fn'] !== undefined && typeof raw['fn'] !== 'function')
		{
			return { ok: false, error: `fn must be a function at steps[${at}]` }
		}
		if (raw['addr'] !== undefined && typeof raw['addr'] !== 'string' && typeof raw['addr'] !== 'number')
		{
			return { ok: false, error: `addr must be a string or number at steps[${at}]` }
		}

		const text = raw['text'];
		const wildcard = raw['wildcard'];
		const hasText = text !== undefined;
		const hasWildcard = wildcard !== undefined;

		if (hasText && hasWildcard)
		{
			return { ok: false, error: `text and wildcard are mutually exclusive at steps[${at}]` }
		}

		if (hasWildcard)
		{
			if (wildcard !== '*' && wildcard !== '**')
			{
				return { ok: false, error: `steps[${at}].wildcard must be * or **` }
			}
			for (const key of Object.keys(raw))
			{
				if (key !== 'wildcard')
				{
					return { ok: false, error: `wildcard step at steps[${at}] must only contain the wildcard key` }
				}
			}
			steps.push({ kind: 'wildcard', wildcard });
			continue
		}

		if (hasText)
		{
			if (typeof text !== 'string')
			{
				return { ok: false, error: `steps[${at}].text must be a string` }
			}
			if (raw['re'] !== undefined)
			{
				return { ok: false, error: `text and re are mutually exclusive at steps[${at}]` }
			}
			steps.push({
				kind: 'condition',
				re: compileZhRegExp(buildZhTextPattern(text)),
				addr: raw['addr'] as string | number | undefined,
				fn: raw['fn'] as IPathConditionStep['fn'],
			});
			continue
		}

		let re: RegExp | undefined;
		if (raw['re'] !== undefined)
		{
			const reInput = raw['re'];
			if (typeof reInput !== 'string' && !(reInput instanceof RegExp))
			{
				return { ok: false, error: `re must be a string or RegExp at steps[${at}]` }
			}
			try
			{
				re = compileZhRegExp(reInput);
			}
			catch
			{
				return { ok: false, error: `Invalid regexp at steps[${at}]: ${reInput}` }
			}
		}

		steps.push({
			kind: 'condition',
			re,
			addr: raw['addr'] as string | number | undefined,
			fn: raw['fn'] as IPathConditionStep['fn'],
		});
	}

	for (let i = 0; i < steps.length; i++)
	{
		if (steps[i].kind === 'wildcard' && steps[i].wildcard === '**')
		{
			if (i === steps.length - 1)
			{
				return { ok: false, error: 'path must not end with **' }
			}
			if (steps[i + 1].kind === 'wildcard')
			{
				return { ok: false, error: `** cannot be followed by a wildcard at steps[${i + 2}]` }
			}
		}
	}

	return { ok: true, steps, maxDepth }
}

/**
 * 路徑回溯搜尋核心：先標準化查詢，再以 DFS 回溯逐步匹配
 * （萬用與條件步驟的候選範圍、跳層規則鏡像 Lua 版 path_query：根層候選為全表扁平清單）
 *
 * Path backtracking search core: normalize the query, then DFS-match step by step
 * (candidate scopes and skip rules mirror the Lua path_query: root candidates are the flat whole table)
 *
 * @param table - 作弊表實例 / Cheat table instance
 * @param query - 路徑查詢 / Path query
 * @param all - true 收集全部完整匹配；false 取第一筆即停 / true collects all complete matches; false stops at the first
 * @returns 單筆或全部匹配結果 / Single or all match results
 */
function pathSearch(table: CheatTable, query: IPathQuery, all: boolean): IPathQueryResult | IPathQueryAllResult
{
	const norm = normalizePathQuery(query);
	if (!norm.ok)
	{
		return { success: false, error: norm.error, error_code: 'INVALID_PARAMS', path: [] }
	}

	const { steps, maxDepth } = norm;
	const path: IPathStepMatch[] = [];
	const records: CheatEntry[] = [];
	const results: IPathMatch[] = [];
	let deepest: IPathStepMatch[] = [];
	let attemptedMax = 0;
	let failure: { error: string, error_code: 'INVALID_PARAMS' | 'FN_ERROR' } | undefined;
	let flatCache: CheatEntry[] | undefined;

	const push = (match: IPathStepMatch, record?: CheatEntry) =>
	{
		path.push(match);
		if (record !== undefined)
		{
			records.push(record)
		}
		if (path.length > deepest.length)
		{
			deepest = [...path]
		}
	};

	const pop = (record?: CheatEntry) =>
	{
		path.pop();
		if (record !== undefined)
		{
			records.pop()
		}
	};

	const search = (index: number, scope?: CheatEntry): boolean =>
	{
		if (failure !== undefined)
		{
			return false
		}

		if (index >= steps.length)
		{
			const hit: IPathMatch =
			{
				depth: path.length,
				path: [...path],
				records: [...records],
				record: records[records.length - 1],
			};

			if (all)
			{
				results.push(hit);
				return false
			}

			results[0] = hit;
			return true
		}

		attemptedMax = Math.max(attemptedMax, index + 1);
		const step = steps[index];

		if (step.kind === 'wildcard' && step.wildcard === '**')
		{
			// 跳 0 層：錨點不變
			push({ index: index + 1, parent: scope, entry: scope, description: PATH_STEP_WILDCARD_DESCRIPTION, wildcard: '**' });
			if (search(index + 1, scope))
			{
				return true
			}
			pop();

			// 再試 1..maxDepth 層：每層依顯示順序展開子條目（根層無錨點，不展開）
			if (scope !== undefined)
			{
				let frontier = [scope];
				for (let depth = 0; depth < maxDepth; depth++)
				{
					const next: CheatEntry[] = [];
					for (const anchor of frontier)
					{
						for (const child of anchor.children)
						{
							if (child.numericId === undefined)
							{
								continue
							}
							next.push(child);
							push({ index: index + 1, parent: scope, entry: child, description: PATH_STEP_WILDCARD_DESCRIPTION, wildcard: '**' });
							if (search(index + 1, child))
							{
								return true
							}
							pop();
						}
					}
					if (next.length === 0)
					{
						break
					}
					frontier = next;
				}
			}
			return false
		}

		if (step.kind === 'wildcard')
		{
			const candidates = scope !== undefined
				? scope.children
				: (flatCache ??= table.filterEntries(() => true));

			for (const record of candidates)
			{
				// 鏡像 Lua：無 ID 條目不可作為路徑節點
				if (record.numericId === undefined)
				{
					continue
				}
				push({
					index: index + 1,
					parent: scope,
					entry: record,
					description: stripDescriptionQuote(record.description),
					wildcard: '*',
					matched: candidates.length,
				}, record);
				if (search(index + 1, record))
				{
					return true
				}
				pop(record);
			}
			return false
		}

		// 條件步驟：根層不設父層限制（搜尋全表），有錨點時限定其子層
		const cond: IEntryQuery = {};
		if (step.re !== undefined)
		{
			cond.re = step.re
		}
		if (step.addr !== undefined)
		{
			cond.addr = step.addr
		}
		if (step.fn !== undefined)
		{
			cond.fn = step.fn
		}

		if (scope !== undefined)
		{
			const parentId = scope.numericId;
			if (parentId === undefined)
			{
				// 不應發生：scope 皆來自已推送的有 ID 條目
				return false
			}
			cond.parentId = parentId;
		}

		const found = table.findEntries(cond);
		if (!found.success)
		{
			failure = { error: found.error, error_code: found.error_code };
			return false
		}

		for (const record of found.records)
		{
			if (record.numericId === undefined)
			{
				continue
			}
			push({
				index: index + 1,
				parent: scope,
				entry: record,
				description: stripDescriptionQuote(record.description),
				matched: found.total,
			}, record);
			if (search(index + 1, record))
			{
				return true
			}
			pop(record);
		}
		return false
	};

	search(0, undefined);

	if (failure !== undefined)
	{
		return { success: false, ...failure, path: deepest }
	}

	if (all)
	{
		return { success: true, total: results.length, results }
	}

	if (results.length > 0)
	{
		return { success: true, ...results[0] }
	}

	return { success: false, error: `No match at step ${attemptedMax}`, error_code: 'NOT_FOUND', path: deepest }
}

/**
 * 依路徑查詢單一條目（對應 CE get_record_by_path）
 * Query a single entry by path (mirrors CE get_record_by_path)
 *
 * @param table - 作弊表實例 / Cheat table instance
 * @param query - 路徑查詢 / Path query
 * @returns 匹配結果或失敗資訊 / Match result or failure info
 */
export function findEntryByPath(table: CheatTable, query: IPathQuery): IPathQueryResult
{
	return pathSearch(table, query, false) as IPathQueryResult
}

/**
 * 依路徑查詢全部匹配（對應 CE get_record_by_path_all）
 * Query all path matches (mirrors CE get_record_by_path_all)
 *
 * @param table - 作弊表實例 / Cheat table instance
 * @param query - 路徑查詢 / Path query
 * @returns 全部匹配結果或失敗資訊 / All match results or failure info
 */
export function findEntryByPathAll(table: CheatTable, query: IPathQuery): IPathQueryAllResult
{
	return pathSearch(table, query, true) as IPathQueryAllResult
}
