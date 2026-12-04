# snes9x-save-file-converter

轉換 SNES9X 存檔狀態 (Save State) 於 Android 與 Windows 格式之間，原始實作為 VBScript。

原始碼 / Original source：[`test/source/SNES9X_SaveFileConverter.vbs`](test/source/SNES9X_SaveFileConverter.vbs)
https://github.com/DavidTsangHW/SNES9X-save-file-converter/tree/master

## 轉換表

| Android | Windows |
| :--- | :--- |
| `.0A.frz` | `.000` |
| `.0B.frz` | `.001` |
| `.0C.frz` | `.002` |
| `.0D.frz` | `.003` |
| `.0E.frz` | `.004` |
| `.0F.frz` | `.005` |
| `.0G.frz` | `.006` |
| `.0H.frz` | `.007` |
| `.0I.frz` | `.008` |
| `.0J.frz` | `.009` |

轉換以檔案時間戳 (Timestamp) 決定：目標不存在即建立，兩者皆存在時僅在來源較新時覆寫；每次執行寫出 `log.txt`。

## CLI

```bash
tsx bin/index.ts
```

依序選擇存檔目錄、確認後執行，完成時回報轉換數量與 `log.txt` 位置。

## API

```ts
import { convertDirectory, getConversionTarget, shouldSyncFile } from 'snes9x-save-file-converter';

getConversionTarget('game.0A.frz'); // => 'game.000'
convertDirectory('/path/to/saves'); // => { count, entries, logPath, log }
```

## Installation

```bash
# Using yarn
yarn add snes9x-save-file-converter

# Using yarn-tool
yarn-tool add snes9x-save-file-converter
# yt is an alias for yarn-tool
yt add snes9x-save-file-converter

# Using pnpm
pnpm add snes9x-save-file-converter

# Using npm
npm install snes9x-save-file-converter
```

[SNES9X_SaveFileConverter.vbs](https://github.com/DavidTsangHW/SNES9X-save-file-converter/tree/master)
