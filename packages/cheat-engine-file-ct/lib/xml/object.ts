import { XMLSerializedAsObject } from 'xmlbuilder2/lib/interfaces';
import { convert } from 'xmlbuilder2';

/**
 * 將單值或陣列統一為陣列，處理 xmlbuilder2 對重複元素的單值／陣列差異

 * @param value - 單值、陣列或 undefined
 * @returns 恆為陣列
 */
export function normalizeToArray<T>(value: T | T[] | undefined): T[]
{
	if (value === undefined || value === null)
	{
		return []
	}

	return Array.isArray(value) ? value : [value]
}

/**
 * XML 序列化基礎類別，提供 XML 字串與物件之間的雙向轉換功能
 */
export class XMLSerialized
{
	/** 原始 XML 物件結構 */
	raw: XMLSerializedAsObject;
	/** 是否省略 XML 宣告頭（預設 true） */
	_headless: boolean = true;

	/**
	 * @param source - XML 原始字串或 Buffer
	 */
	constructor(source: Buffer | string)
	{
		this.raw = convert(source?.toString(), {
			format: "object",
		}) as XMLSerializedAsObject;
	}

	/**
	 * 將內部 XML 物件 deep copy 後回傳
	 * @returns 深拷貝的 XML 物件
	 */
	toJSON()
	{
		return structuredClone(this.raw)
	}

	/**
	 * 將內部物件序列化為格式化的 XML 字串
	 * @returns 格式化的 XML 字串（結尾空白已移除）
	 */
	toString()
	{
		return convert(this.raw, {
			format: "xml",
			prettyPrint: true,
			headless: this._headless,
			indent: ' ',
		})
			.replace(/\s+$/, '')
	}

}
