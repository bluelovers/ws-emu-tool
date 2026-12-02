# ce-extra

## 安裝

將 `autorun/load_ce_extra.lua` 與 `autorun/ce-extra` 複製，或以符號連結 (Symbolic Link) 放置於 Cheat Engine 安裝目錄的 `autorun` 內。

## 自動載入

目前會自動載入 `autorun/ce-extra` 下的 `plugin` 與 `custom-type` 目錄中的所有 `*.lua`。

## 載入時初始化

若檔案需要在載入時進行操作，可回傳一個 function：`init.lua` 會在該檔載入後立即呼叫它，並傳入 `SELF_DIR`（ce-extra 目錄的絕對路徑），供檔案從正確位置讀取資源。


- https://github.com/cheat-engine/cheat-engine/
