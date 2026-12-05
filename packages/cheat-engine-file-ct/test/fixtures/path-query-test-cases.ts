import type { IPathQuery } from '../../lib/cheat-path';
import { EnumPathWildcard } from '../../lib/cheat-path';
import { EnumQueryErrorCode } from '../../lib/query-error';

/**
 * 路徑查詢測試用例：輸入為路徑步驟，預期失敗時提供錯誤代碼
 */
export interface IPathQueryTestCase
{
	/** 用例名稱 */
	name: string,
	/** 查詢輸入 */
	input: IPathQuery,
	/** 預期失敗的錯誤代碼；成功案例省略 */
	expectedError?: EnumQueryErrorCode,
}

/**
 * 路徑查詢測試群組
 */
export interface IPathQueryTestGroup
{
	/** 群組名稱 */
	name: string,
	/** 用例陣列 */
	testCases: IPathQueryTestCase[],
}

/**
 * 路徑查詢測試資料集
 */
export const pathQueryTestGroups: IPathQueryTestGroup[] = [
	{
		name: '單一路徑查詢',
		testCases: [
			{
				name: '文字加萬用步驟',
				input: { steps: [{ text: '或星資訊' }, EnumPathWildcard.SINGLE] },
			},
			{
				name: '文字加跳層與正則',
				input: { steps: [{ text: '或星資訊' }, EnumPathWildcard.MULTI, { re: '工業力' }] },
			},
			{
				name: '完全比對含魔術字元',
				input: { steps: [{ text: '陣營 (?)' }] },
			},
			{
				name: '完全比對含加號與括號',
				input: { steps: [{ text: '建造 建有數量 +6 ( 3 bytes ) 最大 999999' }] },
			},
			{
				name: '部分字串不誤配',
				input: { steps: [{ text: '陣營 (' }] },
				expectedError: EnumQueryErrorCode.NOT_FOUND,
			},
			{
				name: '查無匹配',
				input: { steps: [{ text: '不存在的條目' }] },
				expectedError: EnumQueryErrorCode.NOT_FOUND,
			},
		],
	},
];
