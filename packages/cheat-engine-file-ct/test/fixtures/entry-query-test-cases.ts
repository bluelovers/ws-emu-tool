import type { IEntryQuery } from '../../lib/entry-query';
import { EnumQueryErrorCode } from '../../lib/query-error';

/**
 * 條目查詢測試用例：輸入為查詢條件，預期失敗時提供錯誤代碼
 */
export interface IEntryQueryTestCase
{
	/** 用例名稱 */
	name: string,
	/** 查詢輸入 */
	input: IEntryQuery,
	/** 預期失敗的錯誤代碼；成功案例省略 */
	expectedError?: EnumQueryErrorCode,
}

/**
 * 條目查詢測試群組
 */
export interface IEntryQueryTestGroup
{
	/** 群組名稱 */
	name: string,
	/** 用例陣列 */
	testCases: IEntryQueryTestCase[],
}

/**
 * 條目查詢測試資料集
 */
export const entryQueryTestGroups: IEntryQueryTestGroup[] = [
	{
		name: '條件查詢',
		testCases: [
			{
				name: 're 描述正則',
				input: { re: '技術力' },
			},
			{
				name: 'fn 與 limit',
				input: {
					fn: (entry, description) => description.includes('體') && entry.variableType === '2 Bytes',
					limit: 5,
				},
			},
			{
				name: 're 逸出括號',
				input: { re: '體力 \\(攻方' },
			},
			{
				name: 're any-char 語意',
				input: { re: '陣營.' },
			},
		],
	},
	{
		name: '錯誤回報',
		testCases: [
			{
				name: '空查詢',
				input: {},
				expectedError: EnumQueryErrorCode.INVALID_PARAMS,
			},
			{
				name: 'fn 拋錯',
				input: { fn: () => { throw new Error('boom') } },
				expectedError: EnumQueryErrorCode.FN_ERROR,
			},
			{
				name: '非法正則',
				input: { re: '(' },
				expectedError: EnumQueryErrorCode.INVALID_PARAMS,
			},
			{
				name: '非法正則（未逸出括號）',
				input: { re: '陣營 (?)' },
				expectedError: EnumQueryErrorCode.INVALID_PARAMS,
			},
		],
	},
];
