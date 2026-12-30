import Foundation

/// 使用者在面板改過的毛色，蓋在原本的設定上；整個拿掉就還原。
struct CoatEdit: Codable, Equatable {
    var colors: [String: String] = [:]   // 欄位名見 Coat.swatches
    var hidden: [String]?                // nil = 照原本的開關
    var painted: [Coat.Shape]?           // 用畫筆畫的，蓋在原本的花紋上面
    var wear: CollarWear?                // nil = 照原本。顏色在 colors 的 collar，脫掉再戴回來還是同一個顏色
    var isEmpty: Bool { colors.isEmpty && hidden == nil && painted == nil && wear == nil }
}
extension CoatEdit {
    /// 看不懂的戴法（以後的新版寫的）當作沒選。整筆讀不出來的話，所有貓改過的顏色和花紋都會不見
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        colors = try c.decodeIfPresent([String: String].self, forKey: .colors) ?? [:]; hidden = try c.decodeIfPresent([String].self, forKey: .hidden)
        painted = try c.decodeIfPresent([Coat.Shape].self, forKey: .painted); wear = try? c.decodeIfPresent(CollarWear.self, forKey: .wear)
    }
}
/// 不戴、只戴項圈、加鈴鐺
enum CollarWear: String, CaseIterable, Codable { case off, band, bell; var title: String { tr("collar.\(self)") } }

extension Coat {
    struct Swatch: Identifiable, Equatable { let id: String; var title: String { tr("swatch.\(id)") } }
    private static let fur = ["base", "main", "orange", "dark", "light", "smudge"]
    private static let details = ["eye", "nose", "earInner", "yarn", "collar"]
    /// 還沒戴過項圈的貓，戴上時先用紅色；鈴鐺先用金色
    static let collarRed = "#E2574C", bellGold = "#FFCC45"

    /// 這隻貓可以調的顏色，只列真的有用到的
    var swatches: [Swatch] {
        let used = Set(shapes.map(\.color)).union(["base"])
        return (Coat.fur.filter(used.contains) + Coat.details + (wear == .bell ? ["bell"] : [])).map(Swatch.init)
    }
    /// 畫筆可以用的毛色：原本有的，加上幾種常見的。白貓的主色跟底色一樣，畫了看不出來，不列
    var inks: [Swatch] {
        let used = Set(shapes.map(\.color)), same = !used.contains("main") && colors["main"] == colors["base"]
        return CoatPaint.colors.filter { $0 == "smudge" ? used.contains($0) : $0 != "main" || !same }.map(Swatch.init)
    }
    /// 可以開關的部位，照花紋裡出現的順序
    var groups: [String] { shapes.compactMap(\.group).reduce(into: []) { if !$0.contains($1) { $0.append($1) } } }

    func color(_ id: String) -> String {
        switch id { case "eye", "eyeL": return eye; case "eyeR": return eyeR ?? eye; case "nose": return nose; case "earInner": return earInner; case "yarn": return yarn; case "collar": return collar ?? Coat.collarRed; case "bell": return bellColor ?? Coat.bellGold; default: return colors[id] ?? CoatPaint.spare[id] ?? "#FF00FF" }
    }
    var wear: CollarWear { collar == nil ? .off : bell == true ? .bell : .band }
    func applying(_ e: CoatEdit) -> Coat {
        var c = self
        c.shapes += e.painted ?? []
        for k in CoatPaint.colors where c.colors[k] == nil && (e.colors[k] != nil || e.painted?.contains { $0.color == k } == true) { c.colors[k] = CoatPaint.spare[k] }
        for (k, v) in e.colors where Coat.isHex(v) {
            switch k { case "eye": c.eye = v; case "eyeR": c.eyeR = v; case "nose": c.nose = v; case "earInner": c.earInner = v; case "yarn": c.yarn = v; case "bell": c.bellColor = v; default: if c.colors[k] != nil { c.colors[k] = v } }
        }
        if c.eyeR?.uppercased() == c.eye.uppercased() { c.eyeR = nil }
        if let h = e.hidden { c.hidden = h }
        let w = e.wear ?? wear
        c.collar = w == .off ? nil : e.colors["collar"].flatMap { Coat.isHex($0) ? $0 : nil } ?? color("collar"); c.bell = w == .bell ? true : nil; if w != .bell { c.bellColor = nil }
        return c
    }
    static func isHex(_ s: String) -> Bool { s.wholeMatch(of: #/#[0-9A-Fa-f]{6}/#) != nil }

    /// 決定花紋貼圖長相的部分；不同就要重畫貼圖（眼睛、鼻子、耳朵內側是直接給 shader 的，不用重畫）
    struct Look: Equatable {
        let colors: [String: String], hidden: [String], shapes: [Shape]
        /// 跟之前比，哪幾個部位要重畫
        func parts(since old: Look) -> [Int] {
            let same = hidden == old.hidden && old.colors.allSatisfy { colors[$0.key] == $0.value }
            return Coat.parts.indices.filter { i in !same || shapes.filter { $0.part == Coat.parts[i] } != old.shapes.filter { $0.part == Coat.parts[i] } }
        }
    }
    // Fork: no sorted() here — look is built on every draw (up to 60fps) just to
    // compare against the cached texture. Writers store hidden in a stable order
    // (PanelCoat sorts it), and a pure reorder would only cost one extra repaint.
    var look: Look { Look(colors: colors, hidden: hidden ?? [], shapes: shapes) }
}

/// 所有的貓：使用者自己的（存在使用者資料夾，重新打包不會不見），加上用 --cats 指定的（開發用，不能改名和刪除）。
/// 發佈的 app 不附任何貓，第一次打開時先放一隻，讓使用者馬上有指標貓可以用，再引導他做自己的。
final class CatLibrary: ObservableObject {
    static let userFolder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appendingPathComponent("CatCursor/cats")
    static let nameLimit = 16

    /// 永遠至少有一隻
    @Published private(set) var cats: [Coat]
    /// 這次打開時先放的那隻的 id；使用者挑好第一隻或離開引導之後是 nil
    private(set) var starter: String?
    static var firstPick: Coat { CoatTemplates.all.first { $0.id == "black" }! }   // fork default: plain black cat
    private let builtIn: Set<String>, folder: URL?

    /// folder 是 nil 時只放在記憶體（截圖與測試用）
    init(builtIn: [Coat], folder: URL?) {
        self.builtIn = Set(builtIn.map(\.id)); self.folder = folder
        let mine = (folder.map(Coat.load(from:)) ?? []).filter { c in !builtIn.contains { $0.id == c.id } }
        cats = builtIn + mine
        guard cats.isEmpty else { return }
        let c = made(CatLibrary.firstPick, name: "")
        cats = [c]; starter = c.id; try? save(c)   // 存不進去也照樣能用，下次再放一隻
    }
    func isMine(_ id: String) -> Bool { !builtIn.contains(id) }
    subscript(id: String) -> Coat? { cats.first { $0.id == id } }

    /// 用基本毛色新增一隻，回傳新的貓。沒取名字就用毛色的名稱
    func add(_ template: Coat, name: String) throws -> Coat {
        let c = made(template, name: name); try save(c); cats.append(c); return c
    }
    private func made(_ template: Coat, name: String) -> Coat {
        var c = template
        c.id = "my-" + UUID().uuidString.prefix(8).lowercased(); c.name = CatLibrary.clean(name, or: template.kind)
        c.order = (cats.compactMap(\.order).max() ?? 0) + 1; return c
    }
    /// 引導裡挑好第一隻：直接換掉先放的那隻，不會多出一隻
    func adopt(_ template: Coat, name: String) throws -> Coat {
        guard let i = cats.firstIndex(where: { $0.id == starter }) else { return try add(template, name: name) }
        var c = made(template, name: name); c.id = cats[i].id; c.order = cats[i].order
        try save(c); cats[i] = c; starter = nil; return c
    }
    func endWelcome() { starter = nil }
    /// 別人給的貓。已經有一模一樣的就不再加一份，直接用原本那隻
    func bring(_ c: Coat) throws -> Coat {
        let new = try CatFile.plain(c)
        if let old = cats.first(where: { (try? CatFile.plain($0)) == new }) { return old }
        return try starter != nil ? adopt(c, name: c.name) : add(c, name: c.name)
    }
    func rename(_ id: String, to name: String) throws {
        guard isMine(id), let i = cats.firstIndex(where: { $0.id == id }) else { return }
        var c = cats[i]; c.name = CatLibrary.clean(name, or: c.name); try save(c); cats[i] = c
    }
    /// 只剩一隻就不能刪，指標不能沒有貓
    func canRemove(_ id: String) -> Bool { isMine(id) && cats.count > 1 }
    /// 設定檔移到垃圾桶，還救得回來
    func remove(_ id: String) throws {
        guard canRemove(id), let i = cats.firstIndex(where: { $0.id == id }) else { return }
        if let f = file(id), FileManager.default.fileExists(atPath: f.path) { try FileManager.default.trashItem(at: f, resultingItemURL: nil) }
        cats.remove(at: i)
    }

    private func file(_ id: String) -> URL? { folder?.appendingPathComponent(id + ".json") }
    private func save(_ c: Coat) throws {
        guard let folder = folder, let f = file(c.id) else { return }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try e.encode(c).write(to: f, options: .atomic)
    }
    static func clean(_ name: String, or fallback: String) -> String {
        let s = name.components(separatedBy: .controlCharacters).joined().trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty ? fallback : String(s.prefix(nameLimit))
    }
}
