import { XMLSerialized } from './xml/object';
import { XMLSerializedAsObject } from 'xmlbuilder2/lib/interfaces';
import { wrapCheatEntries } from './cheat-entry';
import type { CheatEntry } from './cheat-entry';
import { findEntryConditions } from './entry-query';
import type { IEntryQuery, IEntryQueryResult } from './entry-query';
import { stripDescriptionQuote } from './text/description';
import { findEntryByPath, findEntryByPathAll } from './cheat-path';
import type { IPathQuery, IPathQueryResult, IPathQueryAllResult } from './cheat-path';

/**
 * Cheat Engine table（.CT）解析器，提供對 CheatEntries 的讀取與查詢入口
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
		return wrapCheatEntries(this.root['CheatEntries'] as XMLSerializedAsObject | undefined)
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
		return this.filterEntries(entry => entry.descriptionText === target)[0]
	}

	/**
	 * 多條件掃描所有層級的條目（re / addr / parentId / fn 彼此為 AND 關係，
	 * 對應 CE 位址清單的 findMemoryRecords；至少須提供一個條件）
	 *
	 * @param query - 查詢條件
	 * @returns 成功回傳 total/limit/returned/records，失敗回傳 error 與 error_code
	 */
	findEntries(query: IEntryQuery): IEntryQueryResult
	{
		return findEntryConditions(this, query)
	}

	/**
	 * 依路徑查詢單一條目（對應 CE get_record_by_path）
	 *
	 * @param query - 路徑查詢
	 * @returns 匹配結果或失敗資訊
	 */
	findEntryByPath(query: IPathQuery): IPathQueryResult
	{
		return findEntryByPath(this, query)
	}

	/**
	 * 依路徑查詢全部匹配（對應 CE get_record_by_path_all）
	 *
	 * @param query - 路徑查詢
	 * @returns 全部匹配結果或失敗資訊
	 */
	findEntryByPathAll(query: IPathQuery): IPathQueryAllResult
	{
		return findEntryByPathAll(this, query)
	}
}
