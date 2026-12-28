// File: BlockKind.swift
// 拼塊的分類與種類（名稱、圖示、說明、性質）
import Foundation
import VisualTerminalCore

enum BlockCategory: String, CaseIterable, Identifiable, Sendable {
    case source, filter, output, file, directory, help, shell, control

    var id: String { rawValue }

    var title: String {
        switch self {
        case .source: return "資料來源"
        case .filter: return "過濾與處理"
        case .output: return "輸出"
        case .file: return "檔案"
        case .directory: return "目錄"
        case .help: return "說明"
        case .shell: return "Shell 設定"
        case .control: return "控制運算子"
        }
    }
}

enum BlockKind: String, CaseIterable, Identifiable, Sendable {
    case containerList, containerLogs, readFile
    case search, replace, head, tail, countLines, sort, unique
    case currentDirectory, listDirectory, changeDirectory, directoryStack, makeDirectory, removeDirectory
    case manual
    case text, saveToFile, fileType, download, touchFile, copy, move, remove, rename
    case copyBytes, byteDump, terminalDevice
    case splitArguments, commandType, alias, traceExpansion
    case thenAlways, thenSuccess, thenFailure, background, wait
    case variable, listVariables, childShell
    case embed, unboundCheck
    case historyList, historyRepeat
    case errorOutput, overwriteGuard
    case cutColumns, translate, compareLines, tee, onlineUsers, networkInfo
    case findFiles, locateFiles, updateIndex, compress, decompress, showDate, calendar
    case editFile
    case changeMode, runScript
    case userIdentity, addUser

    var id: String { rawValue }

    var category: BlockCategory {
        switch self {
        case .containerList, .containerLogs, .readFile, .text: return .source
        case .search, .replace, .head, .tail, .countLines, .sort, .unique: return .filter
        case .saveToFile: return .output
        case .fileType, .download, .touchFile, .copy, .move, .remove, .rename, .copyBytes, .byteDump: return .file
        case .currentDirectory, .listDirectory, .changeDirectory, .directoryStack, .makeDirectory, .removeDirectory: return .directory
        case .manual, .splitArguments, .commandType: return .help
        case .alias, .traceExpansion, .variable, .listVariables, .childShell, .unboundCheck, .historyList, .historyRepeat: return .shell
        case .terminalDevice: return .source
        case .thenAlways, .thenSuccess, .thenFailure, .background, .wait, .embed: return .control
        case .errorOutput: return .output
        case .overwriteGuard: return .shell
        case .cutColumns, .translate, .compareLines, .tee: return .filter
        case .onlineUsers, .networkInfo: return .source
        case .findFiles, .locateFiles, .updateIndex, .compress, .decompress: return .file
        case .showDate, .calendar: return .source
        case .editFile: return .file
        case .changeMode: return .file
        case .runScript: return .shell
        case .userIdentity, .addUser: return .source
        }
    }

    var isSource: Bool {
        switch self {
        case .containerList, .containerLogs, .readFile, .text,
             .currentDirectory, .listDirectory, .makeDirectory, .removeDirectory, .manual,
             .fileType, .download, .touchFile, .copy, .move, .remove, .rename,
             .copyBytes, .byteDump, .terminalDevice,
             .splitArguments, .commandType, .alias,
             .variable, .listVariables, .childShell,
             .onlineUsers, .networkInfo,
             .findFiles, .locateFiles, .updateIndex, .compress, .decompress, .showDate, .calendar,
             .editFile, .changeMode, .runScript, .userIdentity, .addUser:
            return true
        case .wait: return true
        default: return false
        }
    }

    var isNavigation: Bool {
        switch self {
        case .changeDirectory, .directoryStack: return true
        default: return false
        }
    }

    var isWrite: Bool {
        switch self {
        case .makeDirectory, .removeDirectory, .saveToFile, .download, .touchFile, .copy, .move, .remove, .rename, .copyBytes,
             .updateIndex, .compress, .decompress, .editFile, .changeMode, .addUser: return true
        default: return false
        }
    }

    /// 會寫入檔案，畫面上要顯示「寫入」。tee 是過濾拼塊，所以不能放在 isWrite（isWrite 的拼塊只能單獨一段）
    var writesFile: Bool {
        isWrite || self == .tee
    }

    var isSink: Bool {
        self == .saveToFile
    }

    /// 要用終端機裝置（pty）執行，而且只能單獨使用
    var isTerminal: Bool {
        self == .terminalDevice
    }

    /// 改變工作階段的設定（別名、set -x、變數）或啟動子 shell，一段裡只能單獨使用
    var isSession: Bool {
        self == .alias || self == .traceExpansion || self == .variable || self == .childShell || self == .unboundCheck || self == .historyList || self == .historyRepeat || self == .overwriteGuard
    }

    /// 整個拼塊區只能有這一塊：不能用連接拼塊接其他指令，也不能在背景執行
    var isAlone: Bool {
        switch self {
        case .terminalDevice, .traceExpansion, .unboundCheck, .directoryStack, .historyList, .historyRepeat, .overwriteGuard: return true
        default: return false
        }
    }

    /// 連接拼塊：把前後兩段指令寫在同一行
    var isConnector: Bool {
        connectorSymbol != nil
    }

    /// 連接拼塊在指令裡的寫法
    var connectorSymbol: String? {
        switch self {
        case .thenAlways: return ";"
        case .thenSuccess: return "&&"
        case .thenFailure: return "||"
        case .embed: return "$( )"
        default: return nil
        }
    }

    /// 可以接在「內嵌 $( )」後面，把內嵌的結果當成參數
    var acceptsEmbedded: Bool {
        switch self {
        case .text, .listDirectory, .readFile, .fileType: return true
        default: return false
        }
    }

    /// 後面可以接「錯誤訊息」。刪除不行（rm -i 的詢問也是錯誤輸出，會看不到）；說明文件不行（指令裡有管線，只會作用在 col）
    var acceptsErrorOutput: Bool {
        if isSession || isTerminal || self == .remove || self == .manual { return false }
        return isSource || category == .filter
    }

    var title: String {
        switch self {
        case .containerList: return "容器清單"
        case .containerLogs: return "容器日誌"
        case .readFile: return "讀取檔案"
        case .search: return "搜尋"
        case .replace: return "取代"
        case .head: return "前幾行"
        case .tail: return "後幾行"
        case .countLines: return "計算行數"
        case .sort: return "排序"
        case .unique: return "去除重複"
        case .currentDirectory: return "目前位置"
        case .listDirectory: return "列出目錄"
        case .changeDirectory: return "切換目錄"
        case .directoryStack: return "目錄堆疊"
        case .makeDirectory: return "建立目錄"
        case .removeDirectory: return "刪除空目錄"
        case .manual: return "說明文件"
        case .text: return "輸入文字"
        case .saveToFile: return "存到檔案"
        case .fileType: return "檔案類型"
        case .download: return "下載"
        case .touchFile: return "建立空檔／更新時間"
        case .copy: return "複製"
        case .move: return "搬移／改名"
        case .remove: return "刪除"
        case .rename: return "批次改名"
        case .copyBytes: return "複製位元組（dd）"
        case .byteDump: return "位元組內容（od）"
        case .terminalDevice: return "終端機裝置"
        case .splitArguments: return "拆解參數"
        case .commandType: return "指令類型"
        case .alias: return "別名"
        case .traceExpansion: return "顯示展開"
        case .thenAlways: return "然後（;）"
        case .thenSuccess: return "成功才（&&）"
        case .thenFailure: return "失敗才（||）"
        case .background: return "背景執行（&）"
        case .wait: return "等待（sleep）"
        case .variable: return "變數"
        case .listVariables: return "變數清單"
        case .childShell: return "子 shell（bash）"
        case .embed: return "內嵌 $( )"
        case .unboundCheck: return "檢查變數"
        case .historyList: return "歷史紀錄"
        case .historyRepeat: return "重複執行"
        case .errorOutput: return "錯誤訊息"
        case .overwriteGuard: return "保護檔案"
        case .cutColumns: return "取出欄位（cut）"
        case .translate: return "轉換字元（tr）"
        case .compareLines: return "比較清單（comm）"
        case .tee: return "同時存檔（tee）"
        case .onlineUsers: return "登入的使用者"
        case .networkInfo: return "網路設定"
        case .findFiles: return "尋找檔案（find）"
        case .locateFiles: return "快速尋找（locate）"
        case .updateIndex: return "建立索引（updatedb）"
        case .compress: return "壓縮"
        case .decompress: return "解壓縮"
        case .showDate: return "日期時間（date）"
        case .calendar: return "月曆（cal）"
        case .editFile: return "修改檔案內容（sed -i）"
        case .changeMode: return "變更權限（chmod）"
        case .runScript: return "執行 script"
        case .userIdentity: return "我的帳號"
        case .addUser: return "新增帳號（useradd）"
        }
    }

    var symbol: String {
        switch self {
        case .containerList: return "shippingbox"
        case .containerLogs: return "doc.text"
        case .readFile: return "folder"
        case .search: return "magnifyingglass"
        case .replace: return "text.badge.checkmark"
        case .head: return "arrow.up.to.line"
        case .tail: return "arrow.down.to.line"
        case .countLines: return "number"
        case .sort: return "arrow.up.arrow.down"
        case .unique: return "line.3.horizontal.decrease"
        case .currentDirectory: return "location"
        case .listDirectory: return "list.bullet"
        case .changeDirectory: return "arrow.right.circle"
        case .directoryStack: return "square.stack"
        case .makeDirectory: return "folder.badge.plus"
        case .removeDirectory: return "folder.badge.minus"
        case .manual: return "book"
        case .text: return "character.cursor.ibeam"
        case .saveToFile: return "square.and.arrow.down"
        case .fileType: return "doc.questionmark"
        case .download: return "arrow.down.circle"
        case .touchFile: return "doc.badge.plus"
        case .copy: return "doc.on.doc"
        case .move: return "arrow.right.doc.on.clipboard"
        case .remove: return "trash"
        case .rename: return "pencil.and.list.clipboard"
        case .copyBytes: return "square.stack.3d.down.right"
        case .byteDump: return "number.square"
        case .terminalDevice: return "apple.terminal"
        case .splitArguments: return "text.word.spacing"
        case .commandType: return "questionmark.square"
        case .alias: return "tag"
        case .traceExpansion: return "eye"
        case .thenAlways: return "arrow.right"
        case .thenSuccess: return "checkmark.circle"
        case .thenFailure: return "xmark.circle"
        case .background: return "moon"
        case .wait: return "hourglass"
        case .variable: return "dollarsign.circle"
        case .listVariables: return "list.bullet.rectangle"
        case .childShell: return "macwindow.on.rectangle"
        case .embed: return "curlybraces"
        case .unboundCheck: return "exclamationmark.questionmark"
        case .historyList: return "clock.arrow.circlepath"
        case .historyRepeat: return "repeat"
        case .errorOutput: return "exclamationmark.bubble"
        case .overwriteGuard: return "lock.doc"
        case .cutColumns: return "rectangle.split.3x1"
        case .translate: return "character.textbox"
        case .compareLines: return "arrow.left.arrow.right.square"
        case .tee: return "arrow.triangle.branch"
        case .onlineUsers: return "person.2"
        case .networkInfo: return "network"
        case .findFiles: return "doc.text.magnifyingglass"
        case .locateFiles: return "hare"
        case .updateIndex: return "books.vertical"
        case .compress: return "archivebox"
        case .decompress: return "shippingbox"
        case .showDate: return "clock"
        case .calendar: return "calendar"
        case .editFile: return "pencil.and.list.clipboard"
        case .changeMode: return "lock.open"
        case .runScript: return "scroll"
        case .userIdentity: return "person.crop.circle"
        case .addUser: return "person.badge.plus"
        }
    }

    var summary: String {
        switch self {
        case .containerList: return "列出伺服器上的 docker 容器"
        case .containerLogs: return "讀取指定容器的日誌"
        case .readFile: return "讀取伺服器上的檔案內容"
        case .search: return "篩選含有（或不含）指定文字的行"
        case .replace: return "把文字取代成另一段文字"
        case .head: return "只保留前幾行"
        case .tail: return "只保留後幾行"
        case .countLines: return "計算輸出的行數"
        case .sort: return "依字母或數字排序"
        case .unique: return "去除重複的行"
        case .currentDirectory: return "顯示目前所在的目錄"
        case .listDirectory: return "列出目錄中的檔案與資料夾"
        case .changeDirectory: return "切換到指定目錄"
        case .directoryStack: return "推入或取出目錄堆疊"
        case .makeDirectory: return "建立新的目錄"
        case .removeDirectory: return "刪除空的目錄"
        case .manual: return "查詢指令或檔案的說明"
        case .text: return "自己輸入一行或多行文字"
        case .saveToFile: return "把前面的結果存成檔案（覆蓋或附加）"
        case .fileType: return "判斷檔案的真正類型（不看副檔名）"
        case .download: return "從網址下載檔案到目前位置"
        case .touchFile: return "建立空檔案，或修改檔案的時間"
        case .copy: return "複製檔案或目錄"
        case .move: return "搬移或改名檔案"
        case .remove: return "刪除檔案或目錄（無法復原）"
        case .rename: return "把多個檔名中的文字換掉"
        case .copyBytes: return "從來源複製固定大小的資料到檔案"
        case .byteDump: return "逐位元組顯示檔案內容（八進位、字元或十六進位）"
        case .terminalDevice: return "顯示這個分頁的終端機裝置（tty、who am i），可以接收其他分頁送來的文字"
        case .splitArguments: return "看 shell 把一行參數拆成幾個（引號、空白、反斜線的效果）"
        case .commandType: return "查詢指令是內建、別名還是程式，以及放在哪裡（type、which）"
        case .alias: return "列出、查詢、建立、移除或執行指令的別名（alias）"
        case .traceExpansion: return "執行前先顯示 shell 展開後的指令（set -x）"
        case .thenAlways: return "前一段結束後，不管成功或失敗都執行下一段"
        case .thenSuccess: return "前一段成功（結束碼 0）才執行下一段"
        case .thenFailure: return "前一段失敗（結束碼不是 0）才執行下一段"
        case .background: return "放在最後：不等這一行結束，可以馬上執行別的指令"
        case .wait: return "暫停指定的秒數"
        case .variable: return "設定、匯出或移除 shell 變數（x=42、export、unset）"
        case .listVariables: return "列出全部的變數（set）或已匯出的變數（env）"
        case .childShell: return "啟動另一個 shell，在輸入欄打指令，看得到哪些變數"
        case .embed: return "左邊整段先在子 shell 執行，結果當成右邊指令的參數"
        case .unboundCheck: return "使用不存在的變數時顯示錯誤（set -u）"
        case .historyList: return "列出這個分頁執行過的指令（history）"
        case .historyRepeat: return "再執行一次舊的指令（!!、!編號、!開頭、搜尋）"
        case .errorOutput: return "前一個指令的錯誤訊息要丟掉、存檔或併入輸出（2>）"
        case .overwriteGuard: return "存檔時不覆蓋已經存在的檔案（set -o noclobber）"
        case .cutColumns: return "每一行只留下指定的欄位或字元"
        case .translate: return "把字元換成別的、刪除，或把連續重複的變成一個"
        case .compareLines: return "和另一個檔案比較，找出相同或不同的行（兩邊都要先排序）"
        case .tee: return "把中間的結果存到檔案，同時繼續往下傳"
        case .onlineUsers: return "列出目前登入這台伺服器的使用者（who），或加上他們正在執行的指令（w）"
        case .networkInfo: return "顯示網路介面與 IP 位址（ifconfig、ip）"
        case .findFiles: return "依名稱、類型、時間找檔案，可以對每個檔案執行動作"
        case .locateFiles: return "用索引找檔案，很快，但找不到剛建立的檔案"
        case .updateIndex: return "建立或更新「快速尋找」用的索引"
        case .compress: return "壓縮檔案（gzip、bzip2）"
        case .decompress: return "還原壓縮過的檔案（gunzip、bunzip2）"
        case .showDate: return "顯示伺服器的日期與時間，可以指定格式"
        case .calendar: return "顯示某個月或某一年的月曆"
        case .editFile: return "直接在檔案裡取代文字，不用另外存檔"
        case .changeMode: return "讓檔案可以執行（+x），或改變誰可以讀寫"
        case .runScript: return "執行寫好的 script，或用 source 讓它改變目前的 shell"
        case .userIdentity: return "顯示自己的帳號名稱（whoami），或帳號的編號與群組（id）"
        case .addUser: return "在伺服器上新增一個帳號（需要 root 權限，一般帳號會失敗）"
        }
    }
}
