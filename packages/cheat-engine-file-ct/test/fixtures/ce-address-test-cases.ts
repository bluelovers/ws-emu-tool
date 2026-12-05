import type { ICeAddressParsed, ICeAddressSegments } from '../../lib/address/ce-address';

/**
 * CE 位址切割測試用例
 */
export interface ICeAddressSplitTestCase
{
	/** 用例名稱 */
	name: string,
	/** 輸入位址 */
	input: string,
	/** 預期切割結果 */
	expected: ICeAddressSegments | undefined,
}

/**
 * CE 位址片段加總測試用例
 */
export interface ICeAddressSumTestCase
{
	/** 用例名稱 */
	name: string,
	/** 輸入片段 */
	input: string[],
	/** 預期加總值 */
	expected: number | undefined,
}

/**
 * CE 位址解析測試用例
 */
export interface ICeAddressParseTestCase
{
	/** 用例名稱 */
	name: string,
	/** 輸入位址 */
	input: string,
	/** 預期解析結果 */
	expected: ICeAddressParsed | undefined,
}

/**
 * 位址計算相符測試用例
 */
export interface ICeAddressEqualTestCase
{
	/** 用例名稱 */
	name: string,
	/** 位址 A */
	a: string,
	/** 位址 B */
	b: string,
	/** 預期是否相符 */
	expected: boolean,
}

/**
 * splitCeAddress 測試資料集（切割層僅結構切割，不驗證片段內容）
 */
export const ceAddressSplitTestCases: ICeAddressSplitTestCase[] = [
	{
		name: '模組與多段切割',
		input: '"snes9x-x64.exe"+412C04+0x7E6E3E',
		expected: { module: 'snes9x-x64.exe', segments: ['412C04', '0x7E6E3E'] },
	},
	{
		name: '切割不驗證片段內容',
		input: '"mod"+zz+yy',
		expected: { module: 'mod', segments: ['zz', 'yy'] },
	},
	{
		name: '絕對位址單段',
		input: '0x7E6E3E',
		expected: { segments: ['0x7E6E3E'] },
	},
	{
		name: '僅模組',
		input: '"mod"',
		expected: { module: 'mod', segments: [] },
	},
	{
		name: '未閉合模組引號',
		input: '"mod+0x1',
		expected: undefined,
	},
];

/**
 * sumCeAddressSegments 測試資料集
 */
export const ceAddressSumTestCases: ICeAddressSumTestCase[] = [
	{
		name: '多段十六進位加總',
		input: ['412C04', '0x7E6E3E'],
		expected: 0x412C04 + 0x7E6E3E,
	},
	{
		name: '零段為零',
		input: [],
		expected: 0,
	},
	{
		name: '0x 前綴混合',
		input: ['1', '0x2', '3'],
		expected: 6,
	},
	{
		name: '非法片段',
		input: ['zz'],
		expected: undefined,
	},
	{
		name: '空片段',
		input: [''],
		expected: undefined,
	},
];

/**
 * parseCeAddress 測試資料集
 */
export const ceAddressParseTestCases: ICeAddressParseTestCase[] = [
	{
		name: '模組加多段十六進位加總',
		input: '"snes9x-x64.exe"+412C04+0x7E6E3E',
		expected: { module: 'snes9x-x64.exe', offset: 0x412C04 + 0x7E6E3E },
	},
	{
		name: '三段以上片段加總',
		input: '"mod"+0x1+0x2+0x10+0x100',
		expected: { module: 'mod', offset: 0x1 + 0x2 + 0x10 + 0x100 },
	},
	{
		name: '絕對位址多段加總',
		input: '0x1000+0x20+0x3',
		expected: { offset: 0x1000 + 0x20 + 0x3 },
	},
	{
		name: '單段 0x 前綴',
		input: '0x7E6E3E',
		expected: { offset: 0x7E6E3E },
	},
	{
		name: '單段裸十六進位',
		input: '412C04',
		expected: { offset: 0x412C04 },
	},
	{
		name: '零',
		input: '0',
		expected: { offset: 0 },
	},
	{
		name: '僅模組',
		input: '"snes9x-x64.exe"',
		expected: { module: 'snes9x-x64.exe', offset: 0 },
	},
	{
		name: '非法片段',
		input: '"mod"+0xGG',
		expected: undefined,
	},
	{
		name: '未閉合模組引號',
		input: '"mod+0x1',
		expected: undefined,
	},
	{
		name: '空字串',
		input: '',
		expected: undefined,
	},
];

/**
 * isCeAddressComputedEqual 測試資料集
 */
export const ceAddressEqualTestCases: ICeAddressEqualTestCase[] = [
	{
		name: '字串相符免計算',
		a: 'not-hex!',
		b: 'not-hex!',
		expected: true,
	},
	{
		name: '多段加總與單段相符',
		a: '"snes9x-x64.exe"+412C04+0x7E6E3E',
		b: `"snes9x-x64.exe"+${(0x412C04 + 0x7E6E3E).toString(16)}`,
		expected: true,
	},
	{
		name: '三段與單段相符',
		a: '"mod"+0x1+0x2+0x10',
		b: '"mod"+0x13',
		expected: true,
	},
	{
		name: '模組不同',
		a: '"mod1"+0x1',
		b: '"mod2"+0x1',
		expected: false,
	},
	{
		name: '加總不同',
		a: '"mod"+0x1',
		b: '"mod"+0x2',
		expected: false,
	},
	{
		name: '一邊無法解析',
		a: 'not-hex!',
		b: '0x1',
		expected: false,
	},
	{
		name: '絕對與模組位址',
		a: '0x1',
		b: '"mod"+0x1',
		expected: false,
	},
];
