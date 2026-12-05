import { zhRegExpWithPluginEnabled } from 'regexp-cjk-with-plugin-enabled';

/**
 * 逸出正則魔術字元，使字面值以完全比對語意進入模式
 *
 * @param pattern - 原始字面值 / Raw literal
 * @returns 已逸出的模式片段 / Escaped pattern fragment
 */
export function escapeRegExpPattern(pattern: string): string
{
	return pattern.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')
}

/**
 * 以異體字相容模式編譯正則：建構時支援更彈性的輸入（字串或 RegExp 直傳），其餘行為與 RegExp 完全相同
 *
 * @param re - 正則字串或 RegExp / Regexp string or RegExp
 * @returns 異體字相容正則 / Variant-compat regexp
 */
export function compileZhRegExp(re: string | RegExp): RegExp
{
	return new zhRegExpWithPluginEnabled(re)
}

/**
 * 建立完全比對的錨定模式字串（先逸出魔術字元再加首尾錨點）
 *
 * @param text - 要完全比對的描述文字 / Description text to match exactly
 * @returns 錨定模式字串 / Anchored pattern string
 */
export function buildZhTextPattern(text: string): string
{
	return `^${escapeRegExpPattern(text)}$`
}
