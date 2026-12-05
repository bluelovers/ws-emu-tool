/**
 * 查詢錯誤代碼的 `enum`——條目查詢與路徑查詢失敗結果的單一事實來源 (SSoT)
 * （字串值與 autorun 側 CE Lua 查詢的 error_code 對齊）
 */
export enum EnumQueryErrorCode
{
	/** 查詢參數不合法 */
	INVALID_PARAMS = 'INVALID_PARAMS',
	/** 查無匹配 */
	NOT_FOUND = 'NOT_FOUND',
	/** 自訂 predicate 拋錯 */
	FN_ERROR = 'FN_ERROR',
}

/**
 * 查詢失敗結果的共用形狀，供條目查詢與路徑查詢結果以 `extends` 繼承，
 * 避免各自重複定義 success/error/error_code 造成型別漂移 (Type Drift)
 */
export interface IQueryFailure
{
	/** 查詢是否成功 */
	success: false,
	/** 錯誤訊息 */
	error: string,
	/** 錯誤代碼 */
	error_code: EnumQueryErrorCode,
}
