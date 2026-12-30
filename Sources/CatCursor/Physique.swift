import Foundation

/// 體型：一組相對於標準骨架的倍率，1 = 標準。只影響 Rig 與 Shader，動作和花紋不用跟著改。
struct Physique: Codable, Equatable {
    var head: Float = 1, eye: Float = 1, ear: Float = 1, earSpread: Float = 1
    var neck: Float = 1, length: Float = 1, girth: Float = 1
    var leg: Float = 1, legThick: Float = 1
    var tail: Float = 1, tailThick: Float = 1

    struct Field: Identifiable {
        let id: String, path: WritableKeyPath<Physique, Float>, range: ClosedRange<Float>
        var title: String { tr("shape.\(id)") }
    }
    struct Group: Identifiable { let id: String, fields: [Field]; var title: String { tr("shape.group.\(id)") } }
    /// 控制面板照這個順序排滑桿；存檔與 cats/<id>.json 的 "physique" 用 id 當欄位名
    static let groups = [
        Group(id: "head", fields: [
            Field(id: "head", path: \.head, range: 0.8...1.3),
            Field(id: "eye", path: \.eye, range: 0.75...1.2),
            Field(id: "ear", path: \.ear, range: 0.6...1.4),
            Field(id: "earSpread", path: \.earSpread, range: 0.6...1.2)]),
        Group(id: "body", fields: [
            Field(id: "neck", path: \.neck, range: 0.85...1.35),
            Field(id: "length", path: \.length, range: 0.8...1.3),
            Field(id: "girth", path: \.girth, range: 0.8...1.5)]),
        Group(id: "limbs", fields: [
            Field(id: "leg", path: \.leg, range: 0.7...1.3),
            Field(id: "legThick", path: \.legThick, range: 0.75...1.4),
            Field(id: "tail", path: \.tail, range: 0.4...1.3),
            Field(id: "tailThick", path: \.tailThick, range: 0.7...1.6)]),
    ]
    static let fields = groups.flatMap(\.fields)

    /// Fork default proportions (docs/fork-chibi-spec.md, step A): rounder,
    /// big-headed, short-legged. Every value sits inside the slider ranges
    /// above, so saved cats and .meowcat files need no format change.
    /// Templates carry this as their home physique; cats saved earlier keep
    /// whatever physique they already have.
    static let chibi: Physique = {
        var p = Physique()
        p.head = 1.22; p.eye = 1.18; p.ear = 0.92; p.earSpread = 1.05
        p.neck = 0.92; p.length = 0.88; p.girth = 1.18
        p.leg = 0.82; p.legThick = 1.25; p.tail = 0.85; p.tailThick = 1.35
        return p
    }()

    init() {}
    /// 少寫的欄位用 1，超出範圍或壞掉的值拉回來
    init(from d: Decoder) throws {
        let v = try d.singleValueContainer().decode([String: Float].self)
        for f in Physique.fields { if let x = v[f.id], x.isFinite { self[keyPath: f.path] = min(f.range.upperBound, max(f.range.lowerBound, x)) } }
    }
    func encode(to e: Encoder) throws {
        var c = e.singleValueContainer()
        try c.encode(Dictionary(uniqueKeysWithValues: Physique.fields.map { ($0.id, self[keyPath: $0.path]) }))
    }
}
