import { XMLSerializedAsObject } from 'xmlbuilder2/lib/interfaces';

/**
 * XML 元素物件結構，用於表示 xmlbuilder2 序列化後的元素
 */
export interface IElementObject
{
	/** XML 屬性（以 @ 開頭的 key） */
	[key: `@${string}`]: string

	/**
	 * CDATA 內容（xmlbuilder2 的 CDATA 表示方式）
	 */
	'$'?: string,
	/**
	 * 元素的 innerText 文字內容
	 */
	'#'?: string,
}

/**
 * 元素物件的輸入類型，支援純物件或完整的 XML 序列化物件
 */
export type IElementObjectInput = IElementObject | XMLSerializedAsObject;

/**
 * 將字串或元素物件統一轉換為 IElementObject 格式
 * @param elem - 字串或元素物件
 * @returns 規範化的元素物件
 */
export function _toObject<T extends IElementObjectInput>(elem: string | T): Exclude<T, XMLSerializedAsObject> & IElementObject
{
	if (typeof elem === 'string')
	{
		return {
			'#': elem,
		} as any
	}

	assertElementObject(elem);

	return elem as any
}

/**
 * 設定元素的 CDATA 內容，移除 innerText（#）屬性
 * @param elem - 元素物件或字串
 * @param value - 要設定的 CDATA 值
 * @returns 包含 CDATA 的元素物件
 */
export function setElementCDATA<T extends IElementObjectInput>(elem: string | T, value: string): T & {
	'$': string,
}
{
	elem = _toObject(elem);
	delete elem['#'];
	elem['$'] = value;

	return elem as any
}

/**
 * 設定元素的 innerText 文字內容，移除 CDATA（$）屬性
 * @param elem - 元素物件或字串
 * @param value - 要設定的文字值
 * @returns 包含 innerText 的元素物件
 */
export function setElementInnerText<T extends IElementObjectInput>(elem: string | T, value: string): T & {
	'#': string,
}
{
	elem = _toObject(elem);
	delete elem['$'];
	elem['#'] = value;

	return elem as any
}

/**
 * 檢查元素是否包含 CDATA 內容
 * @param elem - 元素物件
 * @returns 型別收窄為包含 CDATA 的元素
 */
export function existsElementCDATA<T extends IElementObjectInput>(elem: T): elem is T & {
	'$': string,
}
{
	return typeof elem['$']?.length === 'number'
}

/**
 * 檢查元素是否包含 innerText 文字
 * @param elem - 元素物件
 * @returns 型別收窄為包含 innerText 的元素
 */
export function existsElementInnerText<T extends IElementObjectInput>(elem: T): elem is T & {
	'#': string,
}
{
	return typeof elem['#']?.length === 'number'
}

/**
 * 設定元素文字，自動選擇 innerText 或 CDATA 模式（沿用既有模式）
 * @param elem - 元素物件或字串
 * @param value - 要設定的文字值
 * @returns 更新後的元素物件
 */
export function setElementText<T extends IElementObjectInput>(elem: string | T, value: string)
{
	elem = _toObject(elem);

	if (existsElementInnerText(elem))
	{
		return setElementInnerText(elem, value);
	}

	return setElementCDATA(elem, value);
}

/**
 * 取得元素的文字內容，優先取得 CDATA，其次 innerText，最後回傳原始字串
 * @param elem - 元素物件或字串
 * @returns 文字內容
 */
export function getElementText<T extends IElementObjectInput>(elem: string | T): string
{
	if (elem === undefined || elem === null)
	{
		return ''
	}

	return elem['$'] ?? elem['#'] ?? elem as any
}

/**
 * 斷言輸入為合法的元素物件（非陣列的物件）
 * @param elem - 要驗證的值
 */
export function assertElementObject<T extends IElementObject>(elem: unknown): asserts elem is T
{
	if (typeof elem !== 'object' || Array.isArray(elem))
	{
		throw new TypeError()
	}
}

/**
 * 設定元素屬性，自動為普通名稱加上 @ 前綴
 * @param elem - 元素物件
 * @param key - 屬性名稱（可不帶 @ 前綴）
 * @param value - 屬性值
 * @returns 更新後的元素物件
 */
export function setElementAttr<T extends IElementObject>(elem: T,
	key: string,
	value: string | number | boolean,
): IElementObject
{
	assertElementObject(elem);

	if (key !== '#' && key !== '$' && !key.startsWith('@'))
	{
		key = `@${key}`;
	}

	elem[key] = value?.toString();
	return elem
}
