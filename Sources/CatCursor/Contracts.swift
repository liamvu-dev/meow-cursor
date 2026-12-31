import AppKit

// 模組之間的介面。要改這個檔，先跟主 session 確認。

/// 每一幀的滑鼠狀態。座標是 macOS 全域座標（y 往上，單位 pt）。
struct InputFrame {
    var time: Double = 0
    var dt: Float = 1 / 60
    var pointer: CGPoint = .zero
    var left = false, right = false, middle = false
    /// 這一幀的滾動量（pt，往上為正）
    var scroll: Float = 0
    var volumeChanged = false
    /// 系統正在顯示忙碌游標
    var busy = false
    /// 拖的東西不能被蓋住（檔案、進度條、選取的文字、控制面板）：不畫毛線球
    var carrying = false
}

struct Effect {
    enum Kind: CaseIterable { case hearts, zzz, meow, stars, shakeLines, loadDots, rollArcs }
    var kind: Kind
    /// 這個特效出現了幾秒
    var t: Float
}

/// 大腦算出來的結果，畫面照這個畫。
struct CatFrame {
    var pose = Pose()
    /// 0 面向右、-π/2 面向觀眾、π/2 背對
    var yaw: Float = -.pi / 4
    /// 貓腳底中心的螢幕位置（全域座標 pt）
    var root: CGPoint = .zero
    var mode: Mode = .move
    var effects: [Effect] = []
    /// 拖曳中：點擊點標記換成毛線球
    var yarn = false
    var yarnAngle: Float = 0
    /// 距離上次按下幾秒；沒有就是負數
    var clickAge: Float = -1
    /// 畫面有在動，要用高更新率
    var active = true
    /// 睡熟了，之後每一輪呼吸和 Zzz 都一樣。side 是頭偏哪邊，time 是動作的時鐘，puff 是 Zzz 出現了幾秒
    var nap: (side: Float, time: Double, puff: Double)?
}

/// arrow：系統游標留著，不畫標記
enum MarkerStyle: String, CaseIterable, Codable { case laser, paw, arrow, none }
