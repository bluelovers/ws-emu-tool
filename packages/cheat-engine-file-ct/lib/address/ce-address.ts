/**
 * CE 位址解析結果
 */
export interface ICeAddressParsed
{
	/** 模組名（絕對位址為 undefined） */
	module?: string,
	/** 模組相對的十六進位 (Hex) 片段加總值 */
	offset: number,
}

/**
 * 解析 CE 位址：可選的 `"模組"` 前綴，其後為一至多個以 `+` 串接的十六進位 (Hex) 片段
 * （片段可帶 `0x` 前綴，段數不固定）；任一片段非法則回傳 undefined
 *
 * @param address - CE 位址字串
 * @returns 模組與片段加總；無法解析時回傳 undefined
 */
export function parseCeAddress(address: string): ICeAddressParsed | undefined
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

	return module === undefined ? { offset } : { module, offset }
}

/**
 * 判斷兩 CE 位址計算後是否相符：模組相同且十六進位 (Hex) 片段加總相等
 *（任一邊無法解析時回傳 false，字面相符請使用 addr 精確比對）
 *
 * @param a - 位址 A
 * @param b - 位址 B
 * @returns 計算後是否相符
 */
export function isCeAddressComputedEqual(a: string, b: string): boolean
{
	const left = parseCeAddress(a);
	const right = parseCeAddress(b);

	if (left === undefined || right === undefined)
	{
		return false
	}

	return left.module === right.module && left.offset === right.offset
}
