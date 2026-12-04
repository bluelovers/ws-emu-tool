/**
 * SNES9X save state conversion
 *
 * Converts files between Windows and Android formats per the original conversion table:
 * `.000`–`.009` <-> `.0A.frz`–`.0J.frz`
 *
 * @see test/source/SNES9X_SaveFileConverter.vbs
 */
/** 轉換後自動建立的日誌檔名 */
export declare const LOG_FILE_NAME = "log.txt";
/**
 * 取得指定檔名的轉換目標；無符合轉換表時回傳 `undefined`。
 *
 * Strips the Android outer `.frz`, then matches the trailing extension segment against the
 * Windows/Android patterns; the base name keeps its trailing dot to match the original
 * copy-and-append behaviour.
 */
export declare function getConversionTarget(fileName: string): string;
/**
 * Formats any thrown value as a printable message.
 */
export declare function toErrorMessage(error: unknown): string;
/**
 * 決定是否以來源覆寫目標：目標不存在即建立，兩者皆存在時僅在來源較新時覆寫。
 */
export declare function shouldSyncFile(sourceMtimeMs: number, targetMtimeMs?: number): boolean;
/** 一筆實際執行的轉換紀錄 */
export interface ConvertLogEntry {
    /** 來源檔名 */
    source: string;
    /** 來源最後修改時間 */
    sourceMtime: Date;
    /** 轉換目標檔名 */
    target: string;
}
/** 目錄轉換結果 */
export interface ConvertDirectoryResult {
    /** 實際複製的檔案數 */
    count: number;
    /** 轉換明細 */
    entries: ConvertLogEntry[];
    /** 日誌檔完整路徑 */
    logPath: string;
    /** 日誌內容 */
    log: string;
    /** 符合轉換表但轉換失敗的檔案與原因 */
    failures: string[];
}
/**
 * Renders conversion records as log lines: `Copying <source>\t<mtime>\t<target>`.
 */
export declare function formatConvertLog(entries: readonly ConvertLogEntry[]): string;
/**
 * 轉換目錄內所有符合轉換表的存檔，並依時間戳決定覆寫、寫出日誌檔。
 *
 * @param directory 含存檔的目錄
 * @param outputDirectory 轉換結果的輸出目錄；缺省與 `directory` 相同（原地轉換），不存在時自動建立
 */
export declare function convertDirectory(directory: string, outputDirectory?: string): ConvertDirectoryResult;
