/**
 * 移除文字首尾的雙引號外框（CE 的 CT 格式以雙引號包裹 Description）
 *
 * @param description - 原始描述文字
 * @returns 移除外框引號後的文字
 */
export function stripDescriptionQuote(description: string): string
{
	return description.replace(/^"|"$/g, '')
}
