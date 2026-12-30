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
            Field(id: "head", path: \.head, range: 0.8...1.45),
            Field(id: "eye", path: \.eye, range: 0.75...1.6),
            Field(id: "ear", path: \.ear, range: 0.6...1.4),
            Field(id: "earSpread", path: \.earSpread, range: 0.6...1.35)]),
        Group(id: "body", fields: [
            Field(id: "neck", path: \.neck, range: 0.7...1.35),
            Field(id: "length", path: \.length, range: 0.6...1.3),
            Field(id: "girth", path: \.girth, range: 0.8...1.95)]),
        Group(id: "limbs", fields: [
            Field(id: "leg", path: \.leg, range: 0.45...1.3),
            Field(id: "legThick", path: \.legThick, range: 0.75...2.1),
            Field(id: "tail", path: \.tail, range: 0.4...1.3),
            Field(id: "tailThick", path: \.tailThick, range: 0.7...2.2)]),
    ]
    static let fields = groups.flatMap(\.fields)

    /// Fork default proportions (docs/fork-chibi-spec.md): fat round body,
    /// big head, ring eyes, stub legs, thick tail -- the black-cat form
    /// approved 2026-12-30 after render/check rounds. Slider ranges above
    /// were widened to hold these values; the file format is unchanged, so
    /// saved cats and .meowcat files keep working (values clamp on decode).
    /// Templates carry this as their home physique; cats saved earlier keep
    /// whatever physique they already have.
    static let chibi: Physique = {
        var p = Physique()
        p.head = 1.38; p.eye = 1.50; p.ear = 1.0; p.earSpread = 1.18
        p.neck = 0.78; p.length = 0.64; p.girth = 1.86
        p.leg = 0.50; p.legThick = 2.0; p.tail = 1.05; p.tailThick = 1.75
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
