import { XMLSerialized } from './xml/object';
import { XMLSerializedAsObject } from 'xmlbuilder2/lib/interfaces';
import { getElementText, setElementInnerText, setElementText } from './xml/elem-value';
import { normalizeToArray } from './xml/object';
import { compileZhRegExp } from './regexp/zh-regexp';
import { stripDescriptionQuote } from './text/description';
import { findEntryByPath, findEntryByPathAll } from './cheat-path';
import type { IPathQuery, IPathQueryResult, IPathQueryAllResult } from './cheat-path';

/**
 * 條目查詢條件，各欄位彼此為 AND 關係（對應 CE 位址清單的多條件掃描）
 */
export interface IEntryQuery
{
	/** 描述正則；字串以異體字相容模式建構 / Description regexp; strings are built with CJK variant-compat mode */
	re?: string | RegExp,
	/** 位址精確比對（字串或數字） / Exact address match (string or number) */
	addr?: string | number,
	/** 父層 ID；-1 表示僅頂層 / Parent ID; -1 means top-level only */
	parentId?: number,
	/** 自訂 predicate，回傳真值匹配 / Custom predicate; truthy return matches */
	fn?: (entry: CheatEntry, description: string) => unknown,
	/** 回傳筆數上限（不限則省略） / Maximum number of returned entries (omit for unlimited) */
	limit?: number,
}

/**
 * 條目查詢結果，成功時回傳 total/limit/returned/records，失敗時回傳 error 與 error_code
 */
export type IEntryQueryResult =
	{
		/** 查詢是否成功 / Whether the query succeeded */
		success: true,
		/** 符合條件的總筆數 / Total number of matching entries */
		total: number,
		/** 查詢時的 limit（未設定為 undefined） / limit used by the query (undefined when unset) */
		limit?: number,
		/** 實際回傳筆數 / Number of entries actually returned */
		returned: number,
		/** 符合條件的條目 / Matching entries */
		records: CheatEntry[],
	}
	| {
		/** 查詢是否成功 / Whether the query succeeded */
		success: false,
		/** 錯誤訊息 / Error message */
		error: string,
		/** 錯誤代碼 / Error code */
		error_code: 'INVALID_PARAMS' | 'FN_ERROR',
	}

/**
 * 單一作弊條目（CheatEntry）的讀寫封裝，含巢狀子條目
 */
export class CheatEntry
{
	/**
	 * @param raw - CheatEntry 的 XML 物件結構
	 * @param parent - 父層條目（頂層為 undefined） / Parent entry (undefined for top-level entries)
	 */
	constructor(public raw: XMLSerializedAsObject,
		public readonly parent?: CheatEntry,
	)
	{
	}

	/**
	 * 數值化 ID（CE 的 ID 為數字字串）；缺 ID 時回傳 undefined
	 *
	 * @returns ID 數值或 undefined
	 */
	get numericId(): number | undefined
	{
		const parsed = parseInt(this.id, 10);
		return Number.isNaN(parsed) ? undefined : parsed
	}

	/**
	 * 是否為頂層條目（無父層）
	 *
	 * @returns 是否為頂層
	 */
	get isTopLevel(): boolean
	{
		return this.parent === undefined
	}

	/**
	 * 取得條目編號
	 *
	 * @returns ID 字串
	 */
	get id(): string
	{
		return getElementText(this.raw['ID'] as any)
	}

	/**
	 * 設定條目編號
	 *
	 * @param value - 新的 ID
	 */
	set id(value: string)
	{
		this.raw['ID'] = setElementInnerText(this.raw['ID'] as any ?? {}, value) as any
	}

	/**
	 * 取得條目描述（保留 CE 以雙引號包裹的原貌）
	 *
	 * @returns 描述字串
	 */
	get description(): string
	{
		return getElementText(this.raw['Description'] as any)
	}

	/**
	 * 設定條目描述
	 *
	 * @param value - 新的描述
	 */
	set description(value: string)
	{
		this.raw['Description'] = setElementText(this.raw['Description'] as any ?? {}, value) as any
	}

	/**
	 * 取得記憶體位址
	 *
	 * @returns 位址字串（如 `"snes9x-x64.exe"+412C04+0x7E1B68`）
	 */
	get address(): string
	{
		return getElementText(this.raw['Address'] as any)
	}

	/**
	 * 設定記憶體位址
	 *
	 * @param value - 新的位址
	 */
	set address(value: string)
	{
		this.raw['Address'] = setElementInnerText(this.raw['Address'] as any ?? {}, value) as any
	}

	/**
	 * 取得變數型別
	 *
	 * @returns 變數型別字串（如 `2 Bytes`）
	 */
	get variableType(): string
	{
		return getElementText(this.raw['VariableType'] as any)
	}

	/**
	 * 設定變數型別
	 *
	 * @param value - 新的變數型別
	 */
	set variableType(value: string)
	{
		this.raw['VariableType'] = setElementInnerText(this.raw['VariableType'] as any ?? {}, value) as any
	}

	/**
	 * 是否為群組標頭（其值為 '1' 時代表群組）
	 *
	 * @returns 是否為群組標頭
	 */
	get groupHeader(): boolean
	{
		return getElementText(this.raw['GroupHeader'] as any) === '1'
	}

	/**
	 * 設定群組標頭狀態，寫入 '1' 或移除該欄位
	 *
	 * @param value - 是否為群組
	 */
	set groupHeader(value: boolean)
	{
		if (value)
		{
			this.raw['GroupHeader'] = setElementInnerText({}, '1') as any
		}
		else
		{
			delete this.raw['GroupHeader'];
		}
	}

	/**
	 * 取得巢狀子條目（無子條目時回傳空陣列）
	 *
	 * @returns 子 CheatEntry 陣列
	 */
	get children(): CheatEntry[]
	{
		const entries = this.raw['CheatEntries'] as XMLSerializedAsObject | undefined;
		if (!entries)
		{
			return []
		}

		return normalizeToArray(entries['CheatEntry'] as XMLSerializedAsObject | XMLSerializedAsObject[])
			.map(entry => new CheatEntry(entry, this))
	}

	/**
	 * 依描述尋找子條目（深度優先，忽略 CE 的雙引號包裹）
	 *
	 * @param description - 要比對的描述文字
	 * @returns 符合的條目或 undefined
	 */
	findByDescription(description: string): CheatEntry | undefined
	{
		const target = stripDescriptionQuote(description);

		for (const child of this.children)
		{
			if (stripDescriptionQuote(child.description) === target)
			{
				return child
			}

			const found = child.findByDescription(description);
			if (found)
			{
				return found
			}
		}

		return undefined
	}
}

/**
 * Cheat Engine table（.CT）解析器，提供對 CheatEntries 的讀取與條目查找
 */
export class CheatTable extends XMLSerialized
{
	/**
	 * @param source - CT 檔的原始字串或 Buffer
	 */
	constructor(source: Buffer | string)
	{
		super(source);
		this._headless = false;
	}

	/**
	 * 取得 CheatTable 根節點
	 */
	get root()
	{
		return this.raw['CheatTable'] as XMLSerializedAsObject
	}

	/**
	 * 取得頂層作弊條目陣列
	 *
	 * @returns 頂層 CheatEntry 陣列
	 */
	get entries(): CheatEntry[]
	{
		const entries = this.root['CheatEntries'] as XMLSerializedAsObject | undefined;
		if (!entries)
		{
			return []
		}

		return normalizeToArray(entries['CheatEntry'] as XMLSerializedAsObject | XMLSerializedAsObject[])
			.map(entry => new CheatEntry(entry))
	}

	/**
	 * 深度優先搜尋所有層級的條目
	 *
	 * @param predicate - 條件判斷
	 * @returns 符合條件的條目陣列
	 */
	filterEntries(predicate: (entry: CheatEntry) => boolean): CheatEntry[]
	{
		const result: CheatEntry[] = [];

		const walk = (entries: CheatEntry[]) =>
		{
			for (const entry of entries)
			{
				if (predicate(entry))
				{
					result.push(entry)
				}

				walk(entry.children)
			}
		};

		walk(this.entries);

		return result
	}

	/**
	 * 依描述搜尋條目（深度優先，忽略 CE 的雙引號包裹）
	 *
	 * @param description - 要比對的描述文字
	 * @returns 第一個符合的條目或 undefined
	 */
	findEntryByDescription(description: string): CheatEntry | undefined
	{
		const target = stripDescriptionQuote(description);
		return this.filterEntries(entry => stripDescriptionQuote(entry.description) === target)[0]
	}

	/**
	 * 多條件掃描所有層級的條目（re / addr / parentId / fn 彼此為 AND 關係，
	 * 對應 CE 位址清單的 findMemoryRecords；至少須提供一個條件）
	 *
	 * Scan all entry levels with multiple conditions (re / addr / parentId / fn are
	 * combined with AND, mirroring CE's findMemoryRecords; at least one condition required)
	 *
	 * @param query - 查詢條件 / Query conditions
	 * @returns 成功回傳 total/limit/returned/records，失敗回傳 error 與 error_code
	 */
	findEntries(query: IEntryQuery): IEntryQueryResult
	{
		const { re, addr, parentId, fn, limit } = query;

		if (re === undefined && addr === undefined && parentId === undefined && fn === undefined)
		{
			return { success: false, error: 're, parentId, addr or fn required', error_code: 'INVALID_PARAMS' }
		}

		let regex: RegExp | undefined;
		if (re !== undefined)
		{
			if (typeof re !== 'string' && !(re instanceof RegExp))
			{
				return { success: false, error: 're must be a string or RegExp', error_code: 'INVALID_PARAMS' }
			}

			try
			{
				regex = compileZhRegExp(re);
			}
			catch (e)
			{
				return { success: false, error: `Invalid regexp: ${re}`, error_code: 'INVALID_PARAMS' }
			}
		}

		if (addr !== undefined && typeof addr !== 'string' && typeof addr !== 'number')
		{
			return { success: false, error: 'addr must be a string or number', error_code: 'INVALID_PARAMS' }
		}

		if (parentId !== undefined && typeof parentId !== 'number')
		{
			return { success: false, error: 'parentId must be a number', error_code: 'INVALID_PARAMS' }
		}

		if (fn !== undefined && typeof fn !== 'function')
		{
			return { success: false, error: 'fn must be a function', error_code: 'INVALID_PARAMS' }
		}

		const topLevelOnly = parentId === -1;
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
				const description = stripDescriptionQuote(entry.description);

				let matched = true;

				if (topLevelOnly && !entry.isTopLevel)
				{
					matched = false
				}
				else if (parentId !== undefined && !topLevelOnly && entry.parent?.numericId !== parentId)
				{
					matched = false
				}
				else if (regex !== undefined && !regex.test(description))
				{
					matched = false
				}
				else if (addr !== undefined && entry.address !== String(addr))
				{
					matched = false
				}
				else if (fn !== undefined)
				{
					let pass: unknown;
					try
					{
						pass = fn(entry, description)
					}
					catch (e)
					{
						fnError = `fn raised: ${e}`;
						return
					}
					matched = !!pass
				}

				if (matched)
				{
					total++;
					if (limit === undefined || records.length < limit)
					{
						records.push(entry)
					}
				}

				walk(entry.children)
			}
		};

		walk(this.entries);

		if (fnError !== undefined)
		{
			return { success: false, error: fnError, error_code: 'FN_ERROR' }
		}

		return { success: true, total, limit, returned: records.length, records }
	}

	/**
	 * 依路徑查詢單一條目（對應 CE get_record_by_path）
	 * Query a single entry by path (mirrors CE get_record_by_path)
	 *
	 * @param query - 路徑查詢 / Path query
	 * @returns 匹配結果或失敗資訊 / Match result or failure info
	 */
	findEntryByPath(query: IPathQuery): IPathQueryResult
	{
		return findEntryByPath(this, query)
	}

	/**
	 * 依路徑查詢全部匹配（對應 CE get_record_by_path_all）
	 * Query all path matches (mirrors CE get_record_by_path_all)
	 *
	 * @param query - 路徑查詢 / Path query
	 * @returns 全部匹配結果或失敗資訊 / All match results or failure info
	 */
	findEntryByPathAll(query: IPathQuery): IPathQueryAllResult
	{
		return findEntryByPathAll(this, query)
	}
}
