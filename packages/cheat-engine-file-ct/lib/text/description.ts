/**
 * 移除文字首尾的雙引號外框（CE 的 CT 格式以雙引號包裹 Description）
 * Strip the surrounding double quotes from text (CE's CT format wraps Description in double quotes)
 *
 * @param description - 原始描述文字 / Raw description text
 * @returns 移除外框引號後的文字 / Text without surrounding quotes
 */
export function stripDescriptionQuote(description: string): string
{
	return description.replace(/^"|"$/g, '')
}
