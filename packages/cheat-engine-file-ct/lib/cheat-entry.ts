import { XMLSerializedAsObject } from 'xmlbuilder2/lib/interfaces';
import { normalizeToArray } from './xml/object';
import { getElementText, setElementInnerText, setElementText } from './xml/elem-value';
import { stripDescriptionQuote } from './text/description';

/**
 * 將 CheatEntries 容器正規化為 CheatEntry 陣列——頂層與子層共用的唯一包裝來源
 *
 * @param container - CheatEntries 節點（可為 undefined）
 * @param parent - 父層條目（頂層省略）
 * @returns 條目陣列
 */
export function wrapCheatEntries(container: XMLSerializedAsObject | undefined, parent?: CheatEntry): CheatEntry[]
{
	if (!container)
	{
		return []
	}

	return normalizeToArray(container['CheatEntry'] as XMLSerializedAsObject | XMLSerializedAsObject[])
		.map(entry => new CheatEntry(entry, parent))
}

/**
 * 單一作弊條目（CheatEntry）的讀寫封裝，含巢狀子條目
 */
export class CheatEntry
{
	/**
	 * @param raw - CheatEntry 的 XML 物件結構
	 * @param parent - 父層條目（頂層為 undefined）
	 */
	constructor(public raw: XMLSerializedAsObject,
		public readonly parent?: CheatEntry,
	)
	{
	}

	/**
	 * 數值化 ID（CE 的 ID 為數字字串）；缺 ID 時回傳 undefined
	 *
	 * @returns ID 數值或 undefined
	 */
	get numericId(): number | undefined
	{
		const parsed = parseInt(this.id, 10);
		return Number.isNaN(parsed) ? undefined : parsed
	}

	/**
	 * 是否為頂層條目（無父層）
	 *
	 * @returns 是否為頂層
	 */
	get isTopLevel(): boolean
	{
		return this.parent === undefined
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
	 * 取得去除 CE 外框引號的描述文字——所有描述比對的單一事實來源 (SSoT)
	 *
	 * @returns 去除引號後的描述
	 */
	get descriptionText(): string
	{
		return stripDescriptionQuote(this.description)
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
		return wrapCheatEntries(this.raw['CheatEntries'] as XMLSerializedAsObject | undefined, this)
	}

	/**
	 * 依描述尋找子條目（深度優先，忽略 CE 的雙引號包裹）
	 *
	 * @param description - 要比對的描述文字
	 * @returns 符合的條目或 undefined
	 */
	findByDescription(description: string): CheatEntry | undefined
	{
		const target = stripDescriptionQuote(description);

		for (const child of this.children)
		{
			if (child.descriptionText === target)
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
