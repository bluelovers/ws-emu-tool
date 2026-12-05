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
 * 斷言輸入為合法的元素物件（非陣列的物件）
 * @param elem - 要驗證的值
 */
function assertElementObject<T extends IElementObject>(elem: unknown): asserts elem is T
{
	if (typeof elem !== 'object' || Array.isArray(elem))
	{
		throw new TypeError()
	}
}

/**
 * 將字串或元素物件統一轉換為 IElementObject 格式
 * @param elem - 字串或元素物件
 * @returns 規範化的元素物件
 */
function _toObject<T extends IElementObjectInput>(elem: string | T): Exclude<T, XMLSerializedAsObject> & IElementObject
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
function setElementCDATA<T extends IElementObjectInput>(elem: string | T, value: string): T & {
	'$': string,
}
{
	elem = _toObject(elem);
	delete elem['#'];
	elem['$'] = value;

	return elem as any
}

/**
 * 檢查元素是否包含 innerText 文字
 * @param elem - 元素物件
 * @returns 型別收窄為包含 innerText 的元素
 */
function existsElementInnerText<T extends IElementObjectInput>(elem: T): elem is T & {
	'#': string,
}
{
	return typeof elem['#']?.length === 'number'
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
 * 取得元素的文字內容，優先取得 CDATA ($)，其次 innerText (#)；
 * 純字串／數字節點直接轉字串，無文字內容（空元素或僅含子節點）回傳空字串
 *
 * @param elem - 元素物件或字串
 * @returns 文字內容
 */
export function getElementText<T extends IElementObjectInput>(elem: string | T): string
{
	if (elem === undefined || elem === null)
	{
		return ''
	}

	if (typeof elem === 'string' || typeof elem === 'number')
	{
		return String(elem)
	}

	const value = (elem as IElementObject)['$'] ?? (elem as IElementObject)['#'];
	return value === undefined ? '' : String(value);
}
