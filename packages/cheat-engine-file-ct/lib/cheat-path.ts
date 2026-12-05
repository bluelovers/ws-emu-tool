import type { CheatEntry } from './cheat-entry';
import type { CheatTable } from './cheat-table';
import { findEntryConditions, _isEntryQueryResultError } from './entry-query';
import type { IEntryQuery } from './entry-query';
import { EnumQueryErrorCode, type IQueryFailure } from './query-error';
import { buildZhTextPattern, compileZhRegExp } from './regexp/zh-regexp';
import type { ITSAnyOfUnion, ITSPartialRecord } from 'ts-type';

/**
 * 路徑萬用步驟 (Wildcard) 的字面值：`*` 匹配單層、`**` 跳過 0..maxDepth 層
 * （字串值即 CE Lua get_record_by_path 的路徑 DSL 語法，與 record-path.lua 對齊）
 */
export enum EnumPathWildcard
{
	/** 匹配單層 */
	SINGLE = '*',
	/** 跳過 0..maxDepth 層 */
	MULTI = '**',
}

/**
 * 正規化路徑步驟的判別標籤 (Discriminant)（型別鑑別用，非對外值合約）
 */
export enum EnumPathStepKind
{
	/** 萬用步驟 */
	WILDCARD = 'wildcard',
	/** 條件步驟 */
	CONDITION = 'condition',
}

/**
 * 路徑條件步驟，
 * 另含 text 完全比對（與 re 互斥，於標準化時驗證）
 */
export interface IPathConditionStep extends Pick<IEntryQuery, 're' | 'addr' | 'addrComputed' | 'fn'>
{
	/** 描述完全比對（字面值，魔術字元自動逸出） */
	text?: string,
}

/**
 * 路徑萬用步驟（僅可含 wildcard 鍵，其餘欄位以 `never` 排除）
 */
export interface IPathWildcardStep extends ITSPartialRecord<keyof IPathConditionStep, never>
{
	/** 萬用形式 */
	wildcard: EnumPathWildcard,
}

/**
 * 路徑步驟：字面萬用、明示萬用或條件物件
 */
export type IPathStep = EnumPathWildcard | IPathWildcardStep | IPathConditionStep;

/**
 * 路徑查詢：steps 為有序步驟，maxDepth 為 `**` 的最大跳層數（預設 2）
 */
export interface IPathQuery
{
	/** 有序路徑步驟 */
	steps: IPathStep[],
	/** `**` 的最大跳層數（預設 2） */
	maxDepth?: number,
}

/**
 * 路徑單一步驟的匹配紀錄
 */
export interface IPathStepMatch
{
	/** 步驟序號（1-based） */
	index: number,
	/** 錨點條目（上一步選中的條目；根層為 undefined） */
	parent?: CheatEntry,
	/** 該步驟選中的條目（`**` 跳 0 層時為錨點本身） */
	entry?: CheatEntry,
	/** 描述（`**` 步驟為萬用字面值本身） */
	description: string,
	/** 萬用步驟類型（僅 `*` 與 `**`） */
	wildcard?: EnumPathWildcard,
	/** 該步驟的候選總數（僅 `*` 與條件步驟） */
	matched?: number,
}

/**
 * 一條完整路徑的匹配結果
 */
export interface IPathMatch
{
	/** 路徑深度（步驟數） */
	depth: number,
	/** 逐步匹配紀錄 */
	path: IPathStepMatch[],
	/** 各步驟選中的條目（萬用跳層步驟不佔位） */
	records: CheatEntry[],
	/** 最終選中的條目 */
	record: CheatEntry,
}

/**
 * 單一路徑查詢成功結果（對應 CE get_record_by_path）
 */
export interface IPathQuerySuccess extends IPathMatch
{
	/** 查詢是否成功 */
	success: true,
}

/**
 * 全部路徑查詢成功結果（對應 CE get_record_by_path_all；無匹配時 success=true、total=0）
 */
export interface IPathQueryAllSuccess
{
	/** 查詢是否成功 */
	success: true,
	/** 完整匹配總數 */
	total: number,
	/** 全部完整匹配 */
	results: IPathMatch[],
}

/**
 * 路徑查詢失敗結果：失敗形狀繼承 IQueryFailure（與條目查詢共用），
 * 另附失敗時保留的最深部分路徑（驗證錯誤為空陣列）
 */
export interface IPathQueryFailure extends IQueryFailure
{
	/** 失敗時保留的最深部分路徑 */
	path: IPathStepMatch[],
}

/**
 * 單一路徑查詢結果
 */
export type IPathQueryResult = IPathQuerySuccess | IPathQueryFailure;

/**
 * 全部路徑查詢結果
 */
export type IPathQueryAllResult = IPathQueryAllSuccess | IPathQueryFailure;

/**
 * 判斷路徑查詢結果（單筆或全數）是否失敗，並以型別守衛 (Type Guard) 收窄至失敗分支
 */
export function _isPathQueryResultError(result: IPathQueryResult | IPathQueryAllResult): result is Exclude<IPathQueryResult | IPathQueryAllResult, { success: true }>
{
	return !result.success;
}

/**
 * 正規化後的萬用步驟
 */
export interface INormWildcardStep
{
	kind: EnumPathStepKind.WILDCARD,
	wildcard: EnumPathWildcard,
}

/**
 * 正規化後的條件步驟（條件欄位以 `Omit` 繼承自 IEntryQuery，text 已轉為錨定正則）
 */
export interface INormConditionStep extends Omit<IEntryQuery, 're' | 'parentId' | 'limit'>
{
	kind: EnumPathStepKind.CONDITION,
	re?: RegExp,
}

/**
 * 正規化後的路徑步驟（判別聯集 (Discriminated Union)）
 */
export type INormStep = INormWildcardStep | INormConditionStep;

/**
 * 路徑標準化結果
 */
export type INormalizeResult =
	| { success: true, steps: INormStep[], maxDepth: number }
	| { success: false, error: string }

/**
 * 單一步驟標準化結果
 */
export type IPathStepNormalizeResult =
	| { success: true, step: INormStep }
	| { success: false, error: string }

/**
 * 判斷路徑標準化結果是否失敗，並以型別守衛 (Type Guard) 收窄至失敗分支
 */
export function _isNormalizeResultError(result: ITSAnyOfUnion<INormalizeResult>): result is Exclude<INormalizeResult, { success: true }>
{
	return !result.success;
}

/**
 * 判斷單一步驟標準化結果是否失敗，並以型別守衛 (Type Guard) 收窄至失敗分支
 */
export function _isPathStepNormalizeResultError(result: IPathStepNormalizeResult): result is Exclude<IPathStepNormalizeResult, { success: true }>
{
	return !result.success;
}

/**
 * 標準化單一步驟：統一為萬用或條件正規形，並完成該步驟的入場驗證
 *
 * text/re 互斥、
 * 萬用步驟僅 wildcard 鍵、
 * fn/addr/addrComputed 型別檢查
 *
 * @param step - 原始步驟（以 unknown 接受執行期輸入）
 * @param at - 步驟序號（1-based，用於錯誤訊息）
 * @returns 成功回傳正規形步驟，失敗回傳錯誤訊息
 */
function normalizePathStep(step: unknown, at: number): IPathStepNormalizeResult
{
	if (step === EnumPathWildcard.SINGLE || step === EnumPathWildcard.MULTI)
	{
		return { success: true, step: { kind: EnumPathStepKind.WILDCARD, wildcard: step } }
	}

	if (typeof step !== 'object' || step === null || Array.isArray(step))
	{
		return { success: false, error: `steps[${at}] must be an object, ${EnumPathWildcard.SINGLE} / ${EnumPathWildcard.MULTI} or { text = ... } / { wildcard = ... }` }
	}

	const raw = step as Record<string, unknown>;

	if (raw['parentId'] !== undefined)
	{
		return { success: false, error: 'parentId is set by the path' }
	}
	if (raw['fn'] !== undefined && typeof raw['fn'] !== 'function')
	{
		return { success: false, error: `fn must be a function at steps[${at}]` }
	}
	if (raw['addr'] !== undefined && typeof raw['addr'] !== 'string' && typeof raw['addr'] !== 'number')
	{
		return { success: false, error: `addr must be a string or number at steps[${at}]` }
	}
	if (raw['addrComputed'] !== undefined && typeof raw['addrComputed'] !== 'string' && typeof raw['addrComputed'] !== 'number')
	{
		return { success: false, error: `addrComputed must be a string or number at steps[${at}]` }
	}

	const text = raw['text'];
	const wildcard = raw['wildcard'];
	const hasText = text !== undefined;
	const hasWildcard = wildcard !== undefined;

	if (hasText && hasWildcard)
	{
		return { success: false, error: `text and wildcard are mutually exclusive at steps[${at}]` }
	}

	if (hasWildcard)
	{
		if (wildcard !== EnumPathWildcard.SINGLE && wildcard !== EnumPathWildcard.MULTI)
		{
			return { success: false, error: `steps[${at}].wildcard must be ${EnumPathWildcard.SINGLE} or ${EnumPathWildcard.MULTI}` }
		}
		for (const key of Object.keys(raw))
		{
			if (key !== 'wildcard')
			{
				return { success: false, error: `wildcard step at steps[${at}] must only contain the wildcard key` }
			}
		}
		return { success: true, step: { kind: EnumPathStepKind.WILDCARD, wildcard } }
	}

	if (hasText)
	{
		if (typeof text !== 'string')
		{
			return { success: false, error: `steps[${at}].text must be a string` }
		}
		if (raw['re'] !== undefined)
		{
			return { success: false, error: `text and re are mutually exclusive at steps[${at}]` }
		}
		return {
			success: true,
			step: {
				kind: EnumPathStepKind.CONDITION,
				re: compileZhRegExp(buildZhTextPattern(text)),
				addr: raw['addr'] as string | number | undefined,
				addrComputed: raw['addrComputed'] as string | number | undefined,
				fn: raw['fn'] as IEntryQuery['fn'],
			},
		}
	}

	let re: RegExp | undefined;
	if (raw['re'] !== undefined)
	{
		const reInput = raw['re'];
		if (typeof reInput !== 'string' && !(reInput instanceof RegExp))
		{
			return { success: false, error: `re must be a string or RegExp at steps[${at}]` }
		}
		try
		{
			re = compileZhRegExp(reInput);
		}
		catch
		{
			return { success: false, error: `Invalid regexp at steps[${at}]: ${reInput}` }
		}
	}

	return {
		success: true,
		step: {
			kind: EnumPathStepKind.CONDITION,
			re,
			addr: raw['addr'] as string | number | undefined,
			addrComputed: raw['addrComputed'] as string | number | undefined,
			fn: raw['fn'] as IEntryQuery['fn'],
		},
	}
}

/**
 * 路徑查詢標準化與入場驗證：逐步呼叫 normalizePathStep，並檢查萬用配置規則
 * （`**` 不得收尾、其後僅可接條件步驟；鏡像 Lua 版 rp_normalize_path）
 *
 * @param query - 路徑查詢
 * @returns 成功回傳正規化步驟與 maxDepth；失敗回傳錯誤訊息（error_code 一律 INVALID_PARAMS）
 */
export function normalizePathQuery(query: IPathQuery): INormalizeResult
{
	if (!query || !Array.isArray(query.steps) || query.steps.length === 0)
	{
		return { success: false, error: 'steps must be a non-empty array' }
	}

	const maxDepth = query.maxDepth ?? 2;
	if (typeof maxDepth !== 'number' || !Number.isInteger(maxDepth) || maxDepth < 0)
	{
		return { success: false, error: 'maxDepth must be a non-negative integer' }
	}

	const steps: INormStep[] = [];

	for (let i = 0; i < query.steps.length; i++)
	{
		const normalized = normalizePathStep(query.steps[i], i + 1);
		if (_isPathStepNormalizeResultError(normalized))
		{
			return normalized
		}
		steps.push(normalized.step)
	}

	for (let i = 0; i < steps.length; i++)
	{
		const step = steps[i];
		if (step.kind === EnumPathStepKind.WILDCARD && step.wildcard === EnumPathWildcard.MULTI)
		{
			if (i === steps.length - 1)
			{
				return { success: false, error: `path must not end with ${EnumPathWildcard.MULTI}` }
			}
			if (steps[i + 1].kind === EnumPathStepKind.WILDCARD)
			{
				return { success: false, error: `${EnumPathWildcard.MULTI} cannot be followed by a wildcard at steps[${i + 2}]` }
			}
		}
	}

	return { success: true, steps, maxDepth }
}

/**
 * 路徑回溯搜尋 (Backtracking) 執行器：持有單次查詢的路徑狀態，逐步展開萬用與條件步驟
 * （候選範圍與跳層規則鏡像 Lua 版 path_query：根層候選為全表扁平清單、根層不展開 `**`）
 */
class PathQueryRunner
{
	/** 當前路徑（逐步匹配紀錄） */
	private readonly path: IPathStepMatch[] = [];
	/** 各步驟選中的條目 */
	private readonly records: CheatEntry[] = [];
	/** 已完成的完整匹配 */
	private readonly results: IPathMatch[] = [];
	/** 曾推入的最深部分路徑 */
	private deepest: IPathStepMatch[] = [];
	/** 已嘗試到的最大步驟序號（1-based） */
	private attemptedMax = 0;
	/** 搜尋期間的失敗原因（fn 拋錯或條件無效） */
	private failure?: { error: string, error_code: EnumQueryErrorCode };
	/** 根層扁平清單快取（`*` 於根層的候選） */
	private flatCache?: CheatEntry[];

	constructor(private readonly table: CheatTable,
		private readonly steps: INormStep[],
		private readonly maxDepth: number,
		private readonly all: boolean,
	)
	{
	}

	/**
	 * 執行搜尋並依模式回傳結果
	 */
	run(): IPathQueryResult | IPathQueryAllResult
	{
		this.searchPathStep(0, undefined);
		return this.buildResult()
	}

	/**
	 * 推入一個路徑節點；有選中條目時同步推入 records，並更新最深部分路徑
	 *
	 * @param match - 步驟匹配紀錄
	 * @param record - 該步驟選中的條目（萬用跳層步驟省略）
	 */
	private pushPathStep(match: IPathStepMatch, record?: CheatEntry): void
	{
		this.path.push(match);
		if (record !== undefined)
		{
			this.records.push(record)
		}
		if (this.path.length > this.deepest.length)
		{
			this.deepest = [...this.path]
		}
	}

	/**
	 * 彈出最後一個路徑節點（與 pushPathStep 成對）
	 *
	 * @param record - 當初同步推入的條目
	 */
	private popPathStep(record?: CheatEntry): void
	{
		this.path.pop();
		if (record !== undefined)
		{
			this.records.pop()
		}
	}

	/**
	 * 以 DFS 完成整條路徑或展開下一節點
	 *
	 * @param index - 當前步驟索引（0-based）
	 * @param scope - 當前錨點條目（根層為 undefined）
	 * @returns 單筆模式取得完整匹配時回傳 true 以停止回溯
	 */
	private searchPathStep(index: number, scope?: CheatEntry): boolean
	{
		if (this.failure !== undefined)
		{
			return false
		}

		if (index >= this.steps.length)
		{
			return this.recordPathHit()
		}

		this.attemptedMax = Math.max(this.attemptedMax, index + 1);
		const step = this.steps[index];

		if (step.kind === EnumPathStepKind.WILDCARD)
		{
			return step.wildcard === EnumPathWildcard.MULTI
				? this.searchDoubleWildcardStep(index, scope)
				: this.searchWildcardStep(index, scope)
		}

		return this.searchConditionStep(index, step, scope)
	}

	/**
	 * 記錄一次完整匹配；單筆模式取第一筆即停，全數模式繼續回溯
	 *
	 * @returns 單筆模式是否應停止回溯
	 */
	private recordPathHit(): boolean
	{
		const hit: IPathMatch =
		{
			depth: this.path.length,
			path: [...this.path],
			records: [...this.records],
			record: this.records[this.records.length - 1],
		};

		if (this.all)
		{
			this.results.push(hit);
			return false
		}

		this.results[0] = hit;
		return true
	}

	/**
	 * `**` 步驟：先跳 0 層（錨點不變），再依 maxDepth 逐層展開子條目（根層無錨點不展開）
	 *
	 * @param index - 當前步驟索引（0-based）
	 * @param scope - 當前錨點條目
	 * @returns 是否已取得應停止回溯的完整匹配
	 */
	private searchDoubleWildcardStep(index: number, scope?: CheatEntry): boolean
	{
		this.pushPathStep({ index: index + 1, parent: scope, entry: scope, description: EnumPathWildcard.MULTI, wildcard: EnumPathWildcard.MULTI });
		if (this.searchPathStep(index + 1, scope))
		{
			return true
		}
		this.popPathStep();

		if (scope === undefined)
		{
			return false
		}

		let frontier = [scope];
		for (let depth = 0; depth < this.maxDepth; depth++)
		{
			const next: CheatEntry[] = [];
			for (const anchor of frontier)
			{
				for (const child of anchor.children)
				{
					// 鏡像 Lua：無 ID 條目不可作為路徑節點
					if (child.numericId === undefined)
					{
						continue
					}
					next.push(child);
					this.pushPathStep({ index: index + 1, parent: scope, entry: child, description: EnumPathWildcard.MULTI, wildcard: EnumPathWildcard.MULTI });
					if (this.searchPathStep(index + 1, child))
					{
						return true
					}
					this.popPathStep();
				}
			}
			if (next.length === 0)
			{
				break
			}
			frontier = next;
		}

		return false
	}

	/**
	 * `*` 步驟：錨點子層為候選，根層候選為全表扁平清單
	 *
	 * @param index - 當前步驟索引（0-based）
	 * @param scope - 當前錨點條目
	 * @returns 是否已取得應停止回溯的完整匹配
	 */
	private searchWildcardStep(index: number, scope?: CheatEntry): boolean
	{
		const candidates = scope !== undefined
			? scope.children
			: (this.flatCache ??= this.table.filterEntries(() => true));

		for (const record of candidates)
		{
			// 鏡像 Lua：無 ID 條目不可作為路徑節點
			if (record.numericId === undefined)
			{
				continue
			}
			this.pushPathStep({
				index: index + 1,
				parent: scope,
				entry: record,
				description: record.descriptionText,
				wildcard: EnumPathWildcard.SINGLE,
				matched: candidates.length,
			}, record);
			if (this.searchPathStep(index + 1, record))
			{
				return true
			}
			this.popPathStep(record);
		}

		return false
	}

	/**
	 * 條件步驟：根層不設父層限制（搜尋全表），有錨點時限定其子層；
	 * 條件無效或 fn 拋錯時記錄 failure 並中止回溯
	 *
	 * @param index - 當前步驟索引（0-based）
	 * @param step - 已正規化的條件步驟
	 * @param scope - 當前錨點條目
	 * @returns 是否已取得應停止回溯的完整匹配
	 */
	private searchConditionStep(index: number, step: INormConditionStep, scope?: CheatEntry): boolean
	{
		const cond: IEntryQuery = {};
		if (step.re !== undefined)
		{
			cond.re = step.re
		}
		if (step.addr !== undefined)
		{
			cond.addr = step.addr
		}
		if (step.addrComputed !== undefined)
		{
			cond.addrComputed = step.addrComputed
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

		const found = findEntryConditions(this.table, cond);
		if (_isEntryQueryResultError(found))
		{
			this.failure = { error: found.error, error_code: found.error_code };
			return false
		}

		for (const record of found.records)
		{
			if (record.numericId === undefined)
			{
				continue
			}
			this.pushPathStep({
				index: index + 1,
				parent: scope,
				entry: record,
				description: record.descriptionText,
				matched: found.total,
			}, record);
			if (this.searchPathStep(index + 1, record))
			{
				return true
			}
			this.popPathStep(record);
		}

		return false
	}

	/**
	 * 依模式彙整最終結果：失敗優先，其次全數模式，最後單筆模式（無匹配即 NOT_FOUND）
	 */
	private buildResult(): IPathQueryResult | IPathQueryAllResult
	{
		if (this.failure !== undefined)
		{
			return { success: false, ...this.failure, path: this.deepest }
		}

		if (this.all)
		{
			return { success: true, total: this.results.length, results: this.results }
		}

		if (this.results.length > 0)
		{
			return { success: true, ...this.results[0] }
		}

		return { success: false, error: `No match at step ${this.attemptedMax}`, error_code: EnumQueryErrorCode.NOT_FOUND, path: this.deepest }
	}
}

/**
 * 執行路徑查詢：先標準化，再交由 PathQueryRunner 回溯搜尋
 *
 * @param table - 作弊表實例
 * @param query - 路徑查詢
 * @param all - true 收集全部完整匹配；false 取第一筆即停
 * @returns 單筆或全部匹配結果
 */
function runPathQuery(table: CheatTable, query: IPathQuery, all: boolean): IPathQueryResult | IPathQueryAllResult
{
	const norm = normalizePathQuery(query);
	if (_isNormalizeResultError(norm))
	{
		return { success: false, error: norm.error, error_code: EnumQueryErrorCode.INVALID_PARAMS, path: [] }
	}

	return new PathQueryRunner(table, norm.steps, norm.maxDepth, all).run()
}

/**
 * 依路徑查詢單一條目（對應 CE get_record_by_path）
 *
 * @param table - 作弊表實例
 * @param query - 路徑查詢
 * @returns 匹配結果或失敗資訊
 */
export function findEntryByPath(table: CheatTable, query: IPathQuery): IPathQueryResult
{
	return runPathQuery(table, query, false) as IPathQueryResult
}

/**
 * 依路徑查詢全部匹配（對應 CE get_record_by_path_all）
 *
 * @param table - 作弊表實例
 * @param query - 路徑查詢
 * @returns 全部匹配結果或失敗資訊
 */
export function findEntryByPathAll(table: CheatTable, query: IPathQuery): IPathQueryAllResult
{
	return runPathQuery(table, query, true) as IPathQueryAllResult
}
