import type { CheatEntry } from './cheat-entry';
import type { CheatTable } from './cheat-table';
import { EnumQueryErrorCode, type IQueryFailure } from './query-error';
import { compileZhRegExp } from './regexp/zh-regexp';
import { isCeAddressComputedEqual } from './address/ce-address';

/**
 * 條目查詢條件，各欄位彼此為 AND 關係（對應 CE 位址清單的多條件掃描）
 */
export interface IEntryQuery
{
	/** 描述正則；字串以異體字相容模式建構 */
	re?: string | RegExp,
	/** 位址精確比對（字串或數字） */
	addr?: string | number,
	/** 位址計算後比對（模組與十六進位 (Hex) 片段加總相等） */
	addrComputed?: string | number,
	/** 父層 ID；-1 表示僅頂層 */
	parentId?: number,
	/** 自訂 predicate，回傳真值匹配 */
	fn?: (entry: CheatEntry, description: string) => unknown,
	/** 回傳筆數上限（不限則省略） */
	limit?: number,
}

/**
 * 條目查詢成功結果
 */
export interface IEntryQuerySuccess
{
	/** 查詢是否成功 */
	success: true,
	/** 符合條件的總筆數 */
	total: number,
	/** 查詢時的 limit（未設定為 undefined） */
	limit?: number,
	/** 實際回傳筆數 */
	returned: number,
	/** 符合條件的條目 */
	records: CheatEntry[],
}

/**
 * 條目查詢結果：成功回傳 {@link IEntryQuerySuccess}，失敗回傳 error 與 error_code
 * （失敗形狀繼承 IQueryFailure，與路徑查詢共用單一來源）
 */
export type IEntryQueryResult = IEntryQuerySuccess | IQueryFailure;

/**
 * 判斷條目查詢結果是否失敗，並以型別守衛 (Type Guard) 收窄至失敗分支
 */
export function _isEntryQueryResultError(result: IEntryQueryResult): result is Exclude<IEntryQueryResult, { success: true }>
{
	return !result.success;
}

/**
 * 已編譯的查詢條件（以 `Omit` 繼承自 IEntryQuery，正則已完成建構供逐筆比對）
 */
interface ICompiledEntryQuery extends Omit<IEntryQuery, 're'>
{
	/** 已編譯的正則（取代原始 re 欄位） */
	regex?: RegExp,
}

/**
 * 查詢條件編譯結果
 */
type ICompileEntryQueryResult =
	| { success: true, conds: ICompiledEntryQuery }
	| { success: false, error: string }

/**
 * 判斷查詢條件編譯結果是否失敗，並以型別守衛 (Type Guard) 收窄至失敗分支
 */
function _isCompileEntryQueryError(result: ICompileEntryQueryResult): result is Exclude<ICompileEntryQueryResult, { success: true }>
{
	return !result.success;
}

/**
 * 驗證並編譯查詢條件；任一條件不合法即回傳錯誤
 * （含空條件檢查與正則建構失敗，對應 Lua 版 find_records 的入場驗證）
 *
 * @param query - 查詢條件
 * @returns 成功回傳已編譯條件，失敗回傳錯誤訊息
 */
function compileEntryQuery(query: IEntryQuery): ICompileEntryQueryResult
{
	const { re, addr, addrComputed, parentId, fn, limit } = query;

	if (re === undefined && addr === undefined && addrComputed === undefined && parentId === undefined && fn === undefined)
	{
		return { success: false, error: 're, parentId, addr, addrComputed or fn required' }
	}

	let regex: RegExp | undefined;
	if (re !== undefined)
	{
		if (typeof re !== 'string' && !(re instanceof RegExp))
		{
			return { success: false, error: 're must be a string or RegExp' }
		}

		try
		{
			regex = compileZhRegExp(re);
		}
		catch
		{
			return { success: false, error: `Invalid regexp: ${re}` }
		}
	}

	if (addr !== undefined && typeof addr !== 'string' && typeof addr !== 'number')
	{
		return { success: false, error: 'addr must be a string or number' }
	}

	if (addrComputed !== undefined && typeof addrComputed !== 'string' && typeof addrComputed !== 'number')
	{
		return { success: false, error: 'addrComputed must be a string or number' }
	}

	if (parentId !== undefined && typeof parentId !== 'number')
	{
		return { success: false, error: 'parentId must be a number' }
	}

	if (fn !== undefined && typeof fn !== 'function')
	{
		return { success: false, error: 'fn must be a function' }
	}

	return { success: true, conds: { regex, addr, addrComputed, parentId, fn, limit } }
}

/**
 * 逐筆比對條件（regex / addr / addrComputed / fn 為 AND 關係，前項不符即不評估後項）；
 * fn 拋錯時以 fnError 回傳，由呼叫端中止整筆掃描
 *
 * @param entry - 要比對的條目
 * @param conds - 已編譯條件
 * @returns 是否匹配；fn 拋錯時附帶 fnError
 */
function matchEntryConditions(entry: CheatEntry, conds: ICompiledEntryQuery): { pass: boolean, fnError?: string }
{
	const description = entry.descriptionText;

	if (conds.regex !== undefined && !conds.regex.test(description))
	{
		return { pass: false }
	}

	if (conds.addr !== undefined && entry.address !== String(conds.addr))
	{
		return { pass: false }
	}

	if (conds.addrComputed !== undefined && !isCeAddressComputedEqual(entry.address, String(conds.addrComputed)))
	{
		return { pass: false }
	}

	if (conds.fn !== undefined)
	{
		try
		{
			if (!conds.fn(entry, description))
			{
				return { pass: false }
			}
		}
		catch (e)
		{
			return { pass: false, fnError: `fn raised: ${e}` }
		}
	}

	return { pass: true }
}

/**
 * 多條件掃描所有層級的條目（re / addr / addrComputed / parentId / fn 彼此為 AND 關係，
 * 對應 CE 位址清單的 findMemoryRecords；至少須提供一個條件）
 *
 * @param table - 作弊表實例
 * @param query - 查詢條件
 * @returns 成功回傳 total/limit/returned/records，失敗回傳 error 與 error_code
 */
export function findEntryConditions(table: CheatTable, query: IEntryQuery): IEntryQueryResult
{
	const compiled = compileEntryQuery(query);
	if (_isCompileEntryQueryError(compiled))
	{
		return { success: false, error: compiled.error, error_code: EnumQueryErrorCode.INVALID_PARAMS }
	}

	const { conds } = compiled;
	const topLevelOnly = conds.parentId === -1;
	const records: CheatEntry[] = [];
	let total = 0;
	let fnError: string | undefined;

	const walk = (entries: CheatEntry[]) =>
	{
		if (fnError !== undefined)
		{
			return
		}

		for (const entry of entries)
		{
			let pass: boolean;

			if (topLevelOnly && !entry.isTopLevel)
			{
				pass = false
			}
			else if (conds.parentId !== undefined && !topLevelOnly && entry.parent?.numericId !== conds.parentId)
			{
				pass = false
			}
			else
			{
				const matched = matchEntryConditions(entry, conds);
				if (matched.fnError !== undefined)
				{
					fnError = matched.fnError;
					return
				}
				pass = matched.pass
			}

			if (pass)
			{
				total++;
				if (conds.limit === undefined || records.length < conds.limit)
				{
					records.push(entry)
				}
			}

			walk(entry.children)
		}
	};

	walk(table.entries);

	if (fnError !== undefined)
	{
		return { success: false, error: fnError, error_code: EnumQueryErrorCode.FN_ERROR }
	}

	return { success: true, total, limit: conds.limit, returned: records.length, records }
}
