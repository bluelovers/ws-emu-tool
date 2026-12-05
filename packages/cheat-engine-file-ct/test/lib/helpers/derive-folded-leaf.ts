import type { CheatEntry } from '../../../lib/cheat-entry';
import type { CheatTable } from '../../../lib/cheat-table';
import { parseCeAddress } from '../../../lib/address/ce-address';

/**
 * 折疊位址查找結果
 */
export interface IFoldedLeaf
{
	/** 原始值條目 */
	entry: CheatEntry,
	/** 原始位址字串（多段 `+` 形式） */
	raw: string,
	/** 折疊為模組加總的查詢字串 */
	folded: string,
}

/**
 * 取第一個可解析的多段 `+` 位址值條目，並將其位址折疊為「模組+單段總和」形式
 *（段數不固定，折疊後字串必與原始不同，供計算後比對查詢使用）
 *
 * @param table - 作弊表實例
 * @returns 折疊結果；找不到時回傳 undefined
 */
export function _deriveFoldedLeaf(table: CheatTable): IFoldedLeaf | undefined
{
	for (const entry of table.filterEntries((candidate) => (candidate.address.match(/\+/g)?.length ?? 0) >= 2))
	{
		const parsed = parseCeAddress(entry.address);
		if (parsed === undefined)
		{
			continue
		}

		const folded = parsed.module === undefined
			? `0x${parsed.offset.toString(16)}`
			: `"${parsed.module}"+0x${parsed.offset.toString(16)}`;

		return { entry, raw: entry.address, folded }
	}

	return undefined
}
