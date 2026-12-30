import Foundation

/// 快速新增用的基本毛色。每種都是「整隻的底＋花紋＋白色部位」疊起來的一般花紋設定，
/// 每一塊標上 group，面板才能個別開關（關掉的名稱放在 Coat.hidden）。
enum CoatTemplates {
    typealias S = Coat.Shape
    static let whites = ["白鼻樑", "白嘴巴", "白胸口", "白肚子", "白襪子", "白尾尖"]

    // MARK: 零件

    private static func area(_ part: String, _ color: String, _ pts: [[Float]], _ group: String? = nil, fur: Float? = nil, alpha: Float? = nil) -> S {
        S(part: part, color: color, pts: pts, fur: fur, alpha: alpha, group: group)
    }
    private static func stroke(_ part: String, _ color: String, _ width: Float, _ line: [[Float]], _ group: String) -> S {
        S(part: part, color: color, line: line, width: width, group: group)
    }
    /// 左右對稱的一對：角度正負相反
    private static func pair(_ part: String, _ color: String, _ pts: [[Float]], _ group: String?, front: Bool = false, alpha: Float? = nil) -> [S] {
        [pts, pts.map { [front ? $0[0] : $0[0] * (part == "head" ? -1 : 1), part == "head" ? $0[1] : -$0[1]] }].map { area(part, color, $0, group, alpha: alpha) }
    }
    private static let whole: [[Float]] = [[-1, -400], [2, -400], [2, 400], [-1, 400]], wholeEar: [[Float]] = [[-1, -3], [2, -3], [2, 3], [-1, 3]]
    private static let legs = ["legFL", "legFR", "legHL", "legHR"]

    private static func cover(_ color: String) -> [S] {
        [area("head", color, [[-400, -200], [400, -200], [400, 200], [-400, 200]]), area("torso", color, whole), area("tail", color, whole)]
            + legs.map { area($0, color, whole) } + ["earL", "earR"].map { area($0, color, wholeEar) }
    }
    private static var stripes: [S] {
        var s: [S] = []
        let g = "條紋"
        for k: Float in [1, -1] {
            s.append(stroke("head", "dark", 0.016, [[5 * k, 40], [6 * k, 54], [4 * k, 70]], g))
            s.append(stroke("head", "dark", 0.016, [[16 * k, 30], [20 * k, 46], [24 * k, 62]], g))
            s.append(stroke("head", "dark", 0.018, [[45 * k, 4], [58 * k, -1], [72 * k, 2], [88 * k, 10]], g))
            s.append(stroke("head", "dark", 0.015, [[50 * k, -9], [66 * k, -13], [84 * k, -9]], g))
            s.append(stroke("head", "dark", 0.020, [[170 * k, 46], [172 * k, 10], [174 * k, -30]], g))
        }
        let rows: [(Float, Float)] = [(0.94, 100), (0.81, 116), (0.68, 100), (0.55, 96), (0.42, 100), (0.29, 100), (0.13, 104)]
        for (u, v) in rows { s.append(stroke("torso", "dark", 0.032, [[u - 0.03, -v], [u, -50], [u + 0.01, 0], [u, 50], [u - 0.03, v]], g)) }
        s.append(stroke("torso", "dark", 0.045, [[0, 0], [0.5, 2], [1.1, 0], [1.35, 0]], g))
        for l in legs { for u: Float in [0.22, 0.38, 0.54, 0.70] { s.append(stroke(l, "dark", 0.024, [[u, -150], [u + 0.02, 0], [u, 150]], g)) } }
        for u: Float in [0.18, 0.32, 0.46, 0.60, 0.74] { s.append(stroke("tail", "dark", 0.05, [[u, -300], [u, 300]], g)) }
        s.append(stroke("tail", "dark", 0.12, [[0.97, -300], [0.97, 300]], g))
        return s
    }
    private static var whiteParts: [S] {
        var s: [S] = []
        s.append(area("head", "base", [[0, 46], [5, 28], [8, 12], [13, 0], [20, -12], [0, -20], [-20, -12], [-13, 0], [-8, 12], [-5, 28]], "白鼻樑"))
        s.append(area("head", "base", [[0, -4], [14, -5], [28, -11], [44, -20], [58, -32], [66, -50], [80, -95], [-80, -95], [-66, -50], [-58, -32], [-44, -20], [-28, -11], [-14, -5]], "白嘴巴"))
        s += pair("torso", "base", [[0.72, 190], [0.74, 140], [0.86, 112], [1.0, 96], [1.14, 92], [1.3, 104], [1.7, 110], [1.7, 190]], "白胸口")
        s += pair("torso", "base", [[-0.3, 190], [-0.3, 138], [0.1, 130], [0.4, 122], [0.7, 124], [0.9, 134], [0.9, 190]], "白肚子")
        for l in legs { s.append(area(l, "base", [[0.68, -400], [0.72, -120], [0.68, -40], [0.73, 40], [0.68, 130], [0.72, 400], [2, 400], [2, -400]], "白襪子")) }
        s.append(area("tail", "base", [[0.84, -400], [0.80, 0], [0.84, 400], [2, 400], [2, -400]], "白尾尖"))
        return s
    }
    private static var cow: [S] {
        [area("head", "main", [[6, 52], [12, 30], [16, 12], [22, -8], [40, -16], [62, -12], [84, 4], [110, 14], [140, 30], [180, 40], [180, 100], [6, 100]], "左臉黑斑"),
         area("head", "main", [[-14, 60], [-18, 34], [-20, 14], [-34, 24], [-52, 20], [-72, 26], [-104, 34], [-140, 26], [-185, 40], [-185, 100], [-14, 100]], "右臉黑斑"),
         area("earL", "main", wholeEar, "左臉黑斑"), area("earR", "main", wholeEar, "右臉黑斑"),
         area("torso", "main", [[0.52, -20], [0.60, 20], [0.58, 64], [0.70, 96], [0.86, 92], [0.96, 60], [0.92, 20], [0.86, -14], [0.68, -34]], "左背黑斑"),
         area("torso", "main", [[-0.3, -118], [-0.3, 96], [0.04, 104], [0.2, 84], [0.3, 40], [0.26, 0], [0.36, -40], [0.34, -84], [0.16, -112]], "臀部黑斑"),
         area("torso", "main", [[0.62, -70], [0.72, -52], [0.82, -66], [0.84, -96], [0.72, -112], [0.62, -98]], "右肩黑斑"),
         area("legHL", "main", [[-0.2, -170], [-0.2, 60], [0.16, 50], [0.28, -10], [0.26, -90], [0.14, -160]], "臀部黑斑"),
         area("legFR", "main", [[0.3, -60], [0.34, 30], [0.5, 40], [0.56, -10], [0.48, -70]], "右前腳黑斑"),
         area("tail", "main", whole, "黑尾巴")]
    }
    /// 三花：白底，臉從頭頂中分成左橘右黑，身上只有幾塊大而圓的斑。斑的下緣收在眼睛外側，嘴邊和臉頰留白才乾淨
    private static var calico: [S] {
        let side: [[Float]] = [[0, 100], [0, 66], [5, 54], [9, 42], [14, 28], [20, 15], [27, 6], [36, 0], [48, -5], [60, -6], [74, 0], [92, 8], [118, 12], [146, 8], [166, 10], [180, 20], [180, 100]], f: Float = 0.55
        return [area("head", "orange", side, "左臉橘斑", fur: f), area("earL", "orange", wholeEar, "左臉橘斑"),
                area("head", "main", side.map { [-$0[0], $0[1]] }, "右臉黑斑", fur: f), area("earR", "main", wholeEar, "右臉黑斑"),
                area("torso", "orange", [[1.017, 22], [0.965, 63.7], [0.853, 79], [0.745, 80.8], [0.645, 61.1], [0.605, 22], [0.634, -19.9], [0.74, -42], [0.851, -32.2], [0.945, -14.5]], "背上橘斑", fur: f),
                area("torso", "main", [[0.398, 14], [0.332, 74.7], [0.165, 101.1], [-0.006, 102.1], [-0.15, 69.2], [-0.204, 14], [-0.174, -47], [-0.016, -83.4], [0.16, -67.3], [0.294, -37.5]], "臀部黑斑", fur: f),
                area("legHL", "main", [[-0.2, -170], [-0.2, 60], [0.12, 52], [0.22, 0], [0.22, -80], [0.12, -160]], "臀部黑斑", fur: f),
                area("torso", "orange", [[0.529, -86], [0.501, -62.9], [0.41, -51.7], [0.312, -52.5], [0.239, -66.2], [0.209, -86], [0.218, -109.2], [0.305, -124.2], [0.405, -116.9], [0.473, -104.4]], "右腰橘斑", fur: f),
                area("tail", "main", whole, "黑尾巴"), area("tail", "orange", [[0.52, -400], [0.48, -120], [0.53, 0], [0.48, 140], [0.52, 400], [2, 400], [2, -400]], "橘色尾尖", fur: f)]
    }
    /// 毛色交融的一塊：外圍兩圈半透明，看起來像混在一起的毛，而不是貼上去的點
    private static func melt(_ part: String, _ pts: [[Float]], _ group: String) -> [S] {
        let c = pts.reduce([Float(0), 0]) { [$0[0] + $1[0], $0[1] + $1[1]] }.map { $0 / Float(pts.count) }
        return [(Float(1.22), Float(0.28)), (1.10, 0.4), (0.98, 1)].map { k, a in area(part, "orange", pts.map { [c[0] + ($0[0] - c[0]) * k, c[1] + ($0[1] - c[1]) * k] }, group, fur: 1.2, alpha: a) }
    }
    /// 玳瑁：半邊臉橘、半邊臉深，身上兩大片交融的橘毛。不要畫成一顆顆的點，會像豹紋
    private static var tortie: [S] {
        let bib: [[Float]] = [[0.8, 150], [0.94, 126], [1.1, 116], [1.3, 124], [1.7, 130], [1.7, 190], [0.8, 190]], sock: [[Float]] = [[0.62, -400], [0.66, -100], [0.62, 0], [0.66, 120], [0.62, 400], [2, 400], [2, -400]], nape: [[Float]] = [[-150, 60], [-168, 34], [-164, 6], [-184, -14], [-206, 0], [-212, 30], [-200, 60]]
        var s = cover("main")
        s += [area("head", "orange", [[0, 100], [0, 60], [2, 40], [0, 22], [2, 4], [0, -14], [0, -60], [30, -70], [60, -44], [80, -22], [96, -6], [106, 14], [108, 34], [128, 50], [156, 62], [180, 74], [180, 100]], "左半臉橘色", fur: 0.9), area("earL", "orange", wholeEar, "左半臉橘色"),
              area("head", "light", [[-21, -13], [-9, -8], [0, -5], [9, -8], [21, -13], [31, -26], [23, -50], [0, -60], [-23, -50], [-31, -26]], "淺色嘴巴", fur: 0.8)]
        s += melt("torso", [[0.98, -6], [1.06, 40], [1.02, 86], [0.92, 120], [0.76, 124], [0.66, 104], [0.52, 112], [0.4, 92], [0.48, 64], [0.6, 52], [0.62, 20], [0.76, 2]], "左肩橘毛")
        s += melt("torso", [[-0.3, -10], [0.02, -2], [0.16, -22], [0.34, -14], [0.48, -34], [0.44, -62], [0.56, -82], [0.46, -112], [0.26, -106], [0.12, -122], [-0.3, -120]], "右臀橘毛")
        s += melt("head", nape, "後腦橘毛") + melt("head", nape.map { [$0[0] + 360, $0[1]] }, "後腦橘毛")
        s += [area("legHR", "orange", [[-0.2, -190], [-0.2, 60], [0.16, 44], [0.32, -10], [0.3, -90], [0.16, -170]], "右臀橘毛", fur: 1.2),
              area("torso", "light", bib, "淺色胸口", fur: 0.8), area("torso", "light", bib.map { [$0[0], -$0[1]] }, "淺色胸口", fur: 0.8),
              area("legFL", "orange", sock, "左前腳橘襪", fur: 0.8), area("legHR", "orange", sock, "右後腳橘襪", fur: 0.8),
              area("tail", "orange", [[0.66, -400], [0.6, -120], [0.67, 0], [0.61, 140], [0.66, 400], [2, 400], [2, -400]], "橘色尾尖", fur: 1.2)]
        return s
    }
    private static var points: [S] {
        var s = cover("main"); let g = "重點色"
        for (k, a) in [(Float(1.25), Float(0.35)), (1.1, 0.5), (0.92, 1)] {   // 由外往內越來越深
            s.append(area("head", "dark", [[0, 24], [16, 22], [34, 20], [48, 6], [46, -14], [34, -34], [0, -46], [-34, -34], [-46, -14], [-48, 6], [-34, 20], [-16, 22]].map { [$0[0] * k, ($0[1] + 8) * k - 8] }, g, alpha: a))
        }
        for e in ["earL", "earR"] { s.append(area(e, "dark", wholeEar, g)) }
        for l in legs { for (u, a) in [(Float(0.42), Float(0.35)), (0.54, 0.5), (0.66, 1)] { s.append(area(l, "dark", [[u, -400], [u, 400], [2, 400], [2, -400]], g, alpha: a)) } }
        for (u, a) in [(Float(-1), Float(0.6)), (0.15, 1)] { s.append(area("tail", "dark", [[u, -400], [u, 400], [2, 400], [2, -400]], g, alpha: a)) }
        return s
    }

    // MARK: 清單

    /// white 是預設打開的白色部位；offer 是面板會列出來的，本來就是白底的貓只列按了有差別的
    private static func make(_ id: String, _ name: String, _ colors: [String: String], eye: String, nose: String, ear: String, yarn: String, _ shapes: [S], white: [String] = [], offer: [String] = whites) -> Coat {
        var c = colors; c["base"] = c["base"] ?? "#FBF8F4"; c["main"] = c["main"] ?? c["base"]
        return Coat(id: id, name: name, colors: c, eye: eye, nose: nose, earInner: ear, yarn: yarn, shapes: shapes + (shapes.isEmpty ? [] : whiteParts.filter { offer.contains($0.group ?? "") }), physique: .chibi, hidden: shapes.isEmpty ? nil : offer.filter { !white.contains($0) })
    }
    static let all: [Coat] = [
        make("white", "白貓", [:], eye: "#6FA6D2", nose: "#E99A9C", ear: "#F0B9B4", yarn: "#F2A65A", []),
        make("black", "黑貓", ["main": "#29262B"], eye: "#C9A93C", nose: "#6E575C", ear: "#8D6C70", yarn: "#E2574C", cover("main")),
        make("grey", "灰貓", ["main": "#8A919C"], eye: "#D09A3A", nose: "#8C7078", ear: "#C9A3A6", yarn: "#F3C64B", cover("main")),
        make("tuxedo", "賓士貓", ["main": "#29262B"], eye: "#B9B04A", nose: "#E58E92", ear: "#E3A9A6", yarn: "#E2574C", cover("main"), white: ["白嘴巴", "白鼻樑", "白胸口", "白肚子", "白襪子"]),
        make("greywhite", "灰白貓", ["main": "#8A919C"], eye: "#D09A3A", nose: "#E58E92", ear: "#EBB3AE", yarn: "#F3C64B", cover("main"), white: ["白嘴巴", "白鼻樑", "白胸口", "白肚子", "白襪子"]),
        make("cow", "乳牛貓", ["main": "#29262B"], eye: "#A9B24E", nose: "#E58E92", ear: "#EBB3AE", yarn: "#7CC47F", cow, offer: ["白尾尖"]),
        make("orange", "橘貓", ["main": "#DE9A56", "dark": "#B4682B"], eye: "#C48E3E", nose: "#E58C88", ear: "#EBB1A8", yarn: "#8CC8EE", cover("main") + stripes, white: ["白嘴巴"]),
        make("orangewhite", "橘白貓", ["main": "#DE9A56", "dark": "#B4682B"], eye: "#C48E3E", nose: "#E58C88", ear: "#EBB1A8", yarn: "#8CC8EE", cover("main") + stripes, white: ["白嘴巴", "白鼻樑", "白胸口", "白肚子", "白襪子"]),
        make("tabby", "虎斑貓", ["main": "#A98D6C", "dark": "#4A3B30"], eye: "#9FAE4A", nose: "#C97F74", ear: "#DDA79C", yarn: "#E98A5B", cover("main") + stripes, white: ["白嘴巴"]),
        make("silver", "銀虎斑", ["main": "#BFC1C5", "dark": "#54565E"], eye: "#8FB26A", nose: "#CC8680", ear: "#E2B3AC", yarn: "#B79BE0", cover("main") + stripes, white: ["白嘴巴"]),
        make("calico", "三花貓", ["base": "#FFFBF5", "main": "#4A4041", "orange": "#EFA964"], eye: "#8DB565", nose: "#F0989A", ear: "#F7C3B9", yarn: "#F08DB3", calico, offer: ["白尾尖"]),
        make("tortie", "玳瑁貓", ["base": "#FFF3E2", "main": "#55463F", "orange": "#DE9F66", "light": "#F3CDA0"], eye: "#CDB552", nose: "#E2968F", ear: "#E7B7A8", yarn: "#F3C64B", tortie),
        make("siamese", "暹羅貓", ["main": "#EFE3D0", "dark": "#54423A"], eye: "#5F9FD8", nose: "#6B5049", ear: "#A98478", yarn: "#7FB8E8", points, offer: whites.filter { $0 != "白肚子" }),
    ]
}
