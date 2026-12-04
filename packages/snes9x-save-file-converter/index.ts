/**
 * SNES9X save state conversion
 *
 * Converts files between Windows and Android formats per the original conversion table:
 * `.000`–`.009` <-> `.0A.frz`–`.0J.frz`
 *
 * @see test/source/SNES9X_SaveFileConverter.vbs
 */

import * as fs from 'node:fs';
import * as path from 'node:path';

/**
 * Windows format extensions (000–009); index equals the save slot.
 */
export const WINDOWS_EXTENSIONS: readonly string[] = Object.freeze(
	Array.from({ length: 10 }, (_, i) => String(i).padStart(3, '0')),
);

/**
 * Android format extensions (0A.frz–0J.frz), aligned with {@link WINDOWS_EXTENSIONS}.
 */
export const ANDROID_EXTENSIONS: readonly string[] = Object.freeze(
	Array.from({ length: 10 }, (_, i) => `0${String.fromCharCode(65 + i)}.frz`),
);

/** 轉換後自動建立的日誌檔名 */
export const LOG_FILE_NAME = 'log.txt';

/**
 * 取得指定檔名的轉換目標。
 *
 * Strips the Android outer `.frz`, then reads the trailing extension segment to detect the format;
 * the base name keeps its trailing dot to match the original copy-and-append behaviour.
 */
export function getConversionTarget(fileName: string): string
{
	const stripped = fileName.replace(/\.frz$/i, '');

	const dotIndex = stripped.lastIndexOf('.');
	if (dotIndex === -1)
	{
		return;
	}

	const ext = stripped.slice(dotIndex + 1).toUpperCase();
	const base = stripped.slice(0, dotIndex + 1);

	/** Windows -> Android via table index */
	const windowsIndex = WINDOWS_EXTENSIONS.indexOf(ext);
	if (windowsIndex !== -1)
	{
		return base + ANDROID_EXTENSIONS[windowsIndex];
	}

	/** Android -> Windows: 0A–0J -> 000–009 */
	const androidMatch = /^0([A-J])$/i.exec(ext);
	if (androidMatch)
	{
		return base + WINDOWS_EXTENSIONS[androidMatch[1].toUpperCase().charCodeAt(0) - 65];
	}
}

/**
 * 決定是否以來源覆寫目標：目標不存在即建立，兩者皆存在時僅在來源較新時覆寫。
 */
export function shouldSyncFile(sourceMtimeMs: number, targetMtimeMs?: number): boolean
{
	return targetMtimeMs === undefined || sourceMtimeMs > targetMtimeMs;
}

/** 一筆實際執行的轉換紀錄 */
export interface ConvertLogEntry
{
	/** 來源檔名 */
	source: string;
	/** 來源最後修改時間 */
	sourceMtime: Date;
	/** 轉換目標檔名 */
	target: string;
}

/** 目錄轉換結果 */
export interface ConvertDirectoryResult
{
	/** 實際複製的檔案數 */
	count: number;
	/** 轉換明細 */
	entries: ConvertLogEntry[];
	/** 日誌檔完整路徑 */
	logPath: string;
	/** 日誌內容 */
	log: string;
}

/**
 * Renders conversion records as log lines: `Copying <source>\t<mtime>\t<target>`.
 */
export function formatConvertLog(entries: readonly ConvertLogEntry[]): string
{
	return entries
		.map(({ source, sourceMtime, target }) => `Copying ${source}\t${sourceMtime.toISOString()}\t${target}`)
		.join('\n');
}

/**
 * 轉換目錄內所有符合轉換表的存檔，並依時間戳決定覆寫、寫出日誌檔。
 *
 * @param directory 含存檔的目錄
 */
export function convertDirectory(directory: string): ConvertDirectoryResult
{
	const entries: ConvertLogEntry[] = [];

	for (const dirent of fs.readdirSync(directory, { withFileTypes: true }))
	{
		if (!dirent.isFile())
		{
			continue;
		}

		const target = getConversionTarget(dirent.name);
		if (target === null)
		{
			continue;
		}

		const sourcePath = path.join(directory, dirent.name);
		const targetPath = path.join(directory, target);

		const sourceStat = fs.statSync(sourcePath);
		const targetStat = fs.existsSync(targetPath) ? fs.statSync(targetPath) : undefined;

		if (!shouldSyncFile(sourceStat.mtimeMs, targetStat?.mtimeMs))
		{
			continue;
		}

		fs.copyFileSync(sourcePath, targetPath);

		entries.push({
			source: dirent.name,
			sourceMtime: sourceStat.mtime,
			target,
		});
	}

	const log = formatConvertLog(entries);
	const logPath = path.join(directory, LOG_FILE_NAME);

	fs.writeFileSync(logPath, log.length > 0 ? `${log}\n` : '', 'utf8');

	return {
		count: entries.length,
		entries,
		logPath,
		log,
	};
}
