/**
 * CE 位址的模組名共用欄位
 */
export interface ICeAddressModule
{
	/** 模組名（絕對位址為 undefined） */
	module?: string,
}

/**
 * CE 位址切割結果：模組與以 `+` 切出的片段（尚未驗證十六進位 (Hex) 內容）
 */
export interface ICeAddressSegments extends ICeAddressModule
{
	/** 以 `+` 切出的片段（可為 0 個） */
	segments: string[],
}

/**
 * CE 位址解析結果
 */
export interface ICeAddressParsed extends ICeAddressModule
{
	/** 模組相對的十六進位 (Hex) 片段加總值 */
	offset: number,
}

/**
 * 切割層：拆出可選的 `"模組"` 前綴與以 `+` 串接的片段，僅做結構切割、不驗證片段內容
 *
 * @param address - CE 位址字串
 * @returns 模組與片段；結構不合法時回傳 undefined
 */
export function splitCeAddress(address: string): ICeAddressSegments | undefined
{
	if (!address)
	{
		return undefined
	}

	let body = address;
	let module: string | undefined;

	if (body.startsWith('"'))
	{
		const end = body.indexOf('"', 1);
		if (end === -1)
		{
			return undefined
		}
		module = body.slice(1, end);
		body = body.slice(end + 1);
		if (body !== '' && !body.startsWith('+'))
		{
			return undefined
		}
	}

	if (body.startsWith('+'))
	{
		body = body.slice(1);
	}

	const segments = body === '' ? [] : body.split('+');

	return module === undefined ? { segments } : { module, segments }
}

/**
 * 計算層：將片段逐一以十六進位 (Hex) 解析並加總；任一片段非法則回傳 undefined
 *
 * @param segments - 以 `+` 切出的片段
 * @returns 十六進位加總值；無法計算時回傳 undefined
 */
export function sumCeAddressSegments(segments: string[]): number | undefined
{
	let offset = 0;

	for (const segment of segments)
	{
		const hex = segment.replace(/^0[xX]/, '');
		if (!/^[0-9a-fA-F]+$/.test(hex))
		{
			return undefined
		}
		offset += parseInt(hex, 16);
	}

	return offset
}

/**
 * 解析 CE 位址：由切割層拆出模組與片段，再由計算層加總十六進位 (Hex) 片段
 *
 * @param address - CE 位址字串
 * @returns 模組與片段加總；任一層失敗時回傳 undefined
 */
export function parseCeAddress(address: string): ICeAddressParsed | undefined
{
	const split = splitCeAddress(address);
	if (split === undefined)
	{
		return undefined
	}

	const offset = sumCeAddressSegments(split.segments);
	if (offset === undefined)
	{
		return undefined
	}

	return split.module === undefined ? { offset } : { module: split.module, offset }
}

/**
 * 判斷兩 CE 位址計算後是否相符：字串相符時直接回傳 true（免計算），
 * 否則要求模組相同且十六進位 (Hex) 片段加總相等（任一邊無法解析時回傳 false）
 *
 * @param a - 位址 A
 * @param b - 位址 B
 * @returns 計算後是否相符
 */
export function isCeAddressComputedEqual(a: string, b: string): boolean
{
	if (a === b)
	{
		return true
	}

	const left = parseCeAddress(a);
	const right = parseCeAddress(b);

	if (left === undefined || right === undefined)
	{
		return false
	}

	return left.module === right.module && left.offset === right.offset
}
