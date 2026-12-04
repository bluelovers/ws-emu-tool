"use strict";
/**
 * SNES9X save state conversion
 *
 * Converts files between Windows and Android formats per the original conversion table:
 * `.000`–`.009` <-> `.0A.frz`–`.0J.frz`
 *
 * @see test/source/SNES9X_SaveFileConverter.vbs
 */
Object.defineProperty(exports, "__esModule", { value: true });
exports.LOG_FILE_NAME = void 0;
exports.getConversionTarget = getConversionTarget;
exports.toErrorMessage = toErrorMessage;
exports.shouldSyncFile = shouldSyncFile;
exports.formatConvertLog = formatConvertLog;
exports.convertDirectory = convertDirectory;
const tslib_1 = require("tslib");
const node_fs_1 = tslib_1.__importDefault(require("node:fs"));
const node_path_1 = tslib_1.__importDefault(require("node:path"));
/** Android outer compression suffix `.frz`. */
const FRZ_SUFFIX_PATTERN = /\.frz$/i;
/** Windows save extension `000`–`009`; captures the slot digit. */
const WINDOWS_EXTENSION_PATTERN = /^0(\d)$/;
/** Android save extension `0A`–`0J`; captures the slot letter. */
const ANDROID_EXTENSION_PATTERN = /^0([A-J])$/i;
/** 轉換後自動建立的日誌檔名 */
exports.LOG_FILE_NAME = 'log.txt';
/**
 * 取得指定檔名的轉換目標；無符合轉換表時回傳 `undefined`。
 *
 * Strips the Android outer `.frz`, then matches the trailing extension segment against the
 * Windows/Android patterns; the base name keeps its trailing dot to match the original
 * copy-and-append behaviour.
 */
function getConversionTarget(fileName) {
    const stripped = fileName.replace(FRZ_SUFFIX_PATTERN, '');
    const dotIndex = stripped.lastIndexOf('.');
    if (dotIndex === -1) {
        return;
    }
    const ext = stripped.slice(dotIndex + 1);
    const base = stripped.slice(0, dotIndex + 1);
    /** Windows -> Android: `000` -> `0A.frz` */
    const windowsMatch = WINDOWS_EXTENSION_PATTERN.exec(ext);
    if (windowsMatch) {
        const slot = Number(windowsMatch[1]);
        return `${base}0${String.fromCharCode(65 + slot)}.frz`;
    }
    /** Android -> Windows: `0A` -> `000` */
    const androidMatch = ANDROID_EXTENSION_PATTERN.exec(ext);
    if (androidMatch) {
        const slot = androidMatch[1].toUpperCase().charCodeAt(0) - 'A'.charCodeAt(0);
        return `${base}${String(slot).padStart(3, '0')}`;
    }
}
/**
 * Formats any thrown value as a printable message.
 */
function toErrorMessage(error) {
    return error instanceof Error ? error.message : String(error);
}
/**
 * 決定是否以來源覆寫目標：目標不存在即建立，兩者皆存在時僅在來源較新時覆寫。
 */
function shouldSyncFile(sourceMtimeMs, targetMtimeMs) {
    return targetMtimeMs == null || sourceMtimeMs > targetMtimeMs;
}
/**
 * Renders conversion records as log lines: `Copying <source>\t<mtime>\t<target>`.
 */
function formatConvertLog(entries) {
    return entries
        .map(({ source, sourceMtime, target }) => `Copying ${source}\t${sourceMtime.toISOString()}\t${target}`)
        .join('\n');
}
/**
 * 轉換目錄內所有符合轉換表的存檔，並依時間戳決定覆寫、寫出日誌檔。
 *
 * @param directory 含存檔的目錄
 * @param outputDirectory 轉換結果的輸出目錄；缺省與 `directory` 相同（原地轉換），不存在時自動建立
 */
function convertDirectory(directory, outputDirectory = directory) {
    const entries = [];
    const failures = [];
    let dirents;
    try {
        dirents = node_fs_1.default.readdirSync(directory, { withFileTypes: true });
    }
    catch (error) {
        throw new Error(`Unable to read directory "${directory}": ${toErrorMessage(error)}`);
    }
    try {
        node_fs_1.default.mkdirSync(outputDirectory, { recursive: true });
    }
    catch (error) {
        throw new Error(`Unable to create output directory "${outputDirectory}": ${toErrorMessage(error)}`);
    }
    for (const dirent of dirents) {
        if (!dirent.isFile()) {
            continue;
        }
        const target = getConversionTarget(dirent.name);
        if (!target) {
            continue;
        }
        const sourcePath = node_path_1.default.join(directory, dirent.name);
        const targetPath = node_path_1.default.join(outputDirectory, target);
        try {
            const sourceStat = node_fs_1.default.statSync(sourcePath);
            const targetStat = node_fs_1.default.existsSync(targetPath) ? node_fs_1.default.statSync(targetPath) : undefined;
            if (!shouldSyncFile(sourceStat.mtimeMs, targetStat === null || targetStat === void 0 ? void 0 : targetStat.mtimeMs)) {
                continue;
            }
            node_fs_1.default.copyFileSync(sourcePath, targetPath);
            entries.push({
                source: dirent.name,
                sourceMtime: sourceStat.mtime,
                target,
            });
        }
        catch (error) {
            failures.push(`${dirent.name} -> ${target}: ${toErrorMessage(error)}`);
        }
    }
    const log = formatConvertLog(entries);
    const logPath = node_path_1.default.join(outputDirectory, exports.LOG_FILE_NAME);
    try {
        node_fs_1.default.writeFileSync(logPath, log.length > 0 ? `${log}\n` : '', 'utf8');
    }
    catch (error) {
        throw new Error(`Unable to write log file "${logPath}": ${toErrorMessage(error)}`);
    }
    return {
        count: entries.length,
        entries,
        logPath,
        log,
        failures,
    };
}
//# sourceMappingURL=index.js.map