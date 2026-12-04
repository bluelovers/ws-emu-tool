import { XMLSerialized } from './xml/object';
import { XMLSerializedAsObject } from 'xmlbuilder2/lib/interfaces';
import { getElementText, setElementInnerText, setElementText } from './xml/elem-value';
import { normalizeToArray } from './xml/object';

/**
 * 單一作弊條目（CheatEntry）的讀寫封裝，含巢狀子條目
 */
export class CheatEntry
{
	/**
	 * @param raw - CheatEntry 的 XML 物件結構
	 */
	constructor(public raw: XMLSerializedAsObject)
	{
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
			.map(entry => new CheatEntry(entry))
	}

	/**
	 * 依描述尋找子條目（深度優先，忽略 CE 的雙引號包裹）
	 *
	 * @param description - 要比對的描述文字
	 * @returns 符合的條目或 undefined
	 */
	findByDescription(description: string): CheatEntry | undefined
	{
		const target = description.replace(/^"|"$/g, '');

		for (const child of this.children)
		{
			if (child.description.replace(/^"|"$/g, '') === target)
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
		return this.filterEntries(entry => entry.description.replace(/^"|"$/g, '') === description.replace(/^"|"$/g, ''))[0]
	}
}
