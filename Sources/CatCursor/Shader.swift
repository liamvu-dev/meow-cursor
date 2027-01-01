/// Metal shader（執行時編譯，不需要另外裝 Metal toolchain）。
/// 整隻貓是一組平滑融合的膠囊與球（SDF），逐像素走光線；花紋畫在「身體部位座標」上，所以姿勢怎麼變花紋都跟著走。
/// 省電：畫布切成小格，頂點函式先算每一格碰得到哪些部位。空白的格子不畫，其他格子只算碰得到的部位（vmain）。
let shaderSource = """
#include <metal_stdlib>
using namespace metal;

// ---- uniform 索引（對應 Rig.swift）----
#define U_VIEW 0
#define U_CAM 1
#define U_EX 2
#define U_EY 3
#define U_EZ 4
#define U_T 5
#define U_SPINE 6
#define U_HEAD 9
#define U_HF 10
#define U_HL 11
#define U_HU 12
#define U_FACE 13
#define U_LEG 14
#define U_TAIL 26
#define U_EYE 42
#define U_NOSE 43
#define U_EARIN 44
#define U_INK 45
#define U_EAR 46
#define U_BODY 52
#define U_BODY2 53
#define U_EYER 54
// 腿的外接球（中心+半徑，Rig 算的），mapD 跳過碰不到的腿用
#define U_LEGB 55
// 項圈（Rig 的 Collar）。沒戴的貓只有第一個，而且是 0，後面幾個不能讀
#define U_COLLAR 59
#define U_BAND 60
#define U_BANDN 61
#define U_BELL 62
#define U_BELLF 63
#define U_BANDC 64
#define U_BELLC 65
#define TAILN 8

typedef constant float4* U;

float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * 0.25;
}
float cap(float3 p, float4 a, float4 b, thread float& h) {
    float3 pa = p - a.xyz, ba = b.xyz - a.xyz;
    h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h) - mix(a.w, b.w, h);
}
float3 toHead(float3 p, U u) {
    float3 d = p - u[U_HEAD].xyz;
    return float3(dot(d, u[U_HF].xyz), dot(d, u[U_HL].xyz), dot(d, u[U_HU].xyz)) / u[U_BODY].x;
}
float dSpine(float3 p, U u, thread float& uu) {
    float h1, h2, h3;
    float a = cap(p, u[U_SPINE], u[U_SPINE + 1], h1);
    float b = cap(p, u[U_SPINE + 1], u[U_SPINE + 2], h2);
    float H = u[U_BODY].x, nk = u[U_BODY2].z;
    float4 nb = float4(u[U_HEAD].xyz - (u[U_HF].xyz + u[U_HU].xyz) * (0.07 * H), 0.086 * nk);
    float4 na = float4(u[U_SPINE + 2].xyz, 0.098 * nk);
    float c = cap(p, na, nb, h3);
    uu = a < b ? h1 * 0.5 : 0.5 + h2 * 0.5;
    if (c < min(a, b)) uu = 1.0 + h3 * 0.4;
    return smin(smin(a, b, 0.05), c, 0.08);
}
float dLeg(float3 p, U u, int i, thread float& uu) {
    float h1, h2; int o = U_LEG + i * 3;
    float a = cap(p, u[o], u[o + 1], h1), b = cap(p, u[o + 1], u[o + 2], h2);
    float th = u[U_BODY].w;
    float3 toe = u[o + 2].xyz + float3(0.012, 0, -0.002) * th;
    float c = length(p - toe) - 0.046 * th;
    uu = a < b ? h1 * 0.5 : 0.5 + h2 * 0.45;
    if (c < min(a, b)) uu = 1.0;
    return smin(smin(a, b, 0.05), c, 0.04);
}
// Lower bound on dLeg from the leg's bounding sphere (Rig, U_LEGB+i):
// outside the sphere, (dist-radius) undercuts both capsules and the
// toe sphere, minus the smin swell 0.05/4+0.04/4.
// Inside the sphere it is -inf, so callers never skip there.
float legLB(float3 p, U u, int i) {
    float4 b = u[U_LEGB + i]; float d = length(p - b.xyz);
    return d > b.w ? (d - b.w) - 0.0225 : -1e9;
}
float dTail(float3 p, U u, thread float& uu) {
    float m = 1e9; uu = 0;
    for (int i = 0; i < TAILN - 1; i++) {
        float h, d = cap(p, u[U_TAIL + i], u[U_TAIL + i + 1], h);
        if (d < m) { m = d; uu = (float(i) + h) / float(TAILN - 1); }
    }
    return m;
}
float dSkull(float3 q) {
    // Fork form variant C (user 2027-01-01): wider skull, fuller
    // cheeks, shorter/smaller muzzle, blank face.
    float d = length(q * float3(0.98, 0.80, 1.0) - float3(0, 0, 0.012)) - 0.203;
    float3 m = float3(q.x, abs(q.y), q.z);
    d = smin(d, length(m - float3(0.048, 0.090, -0.062)) - 0.118, 0.085);
    d = smin(d, length(m - float3(0.115, 0.018, -0.058)) - 0.034, 0.055);
    return d;
}
// Lower bounds from the bounding spheres Rig computes (tail centre
// u[U_TAIL+3] radius U_BODY2.w; ear centroid radius in first ear point's
// w): lb <= true SDF, so callers can skip the expensive part whenever
// even lb cannot change their result.
float tailLB(float3 p, U u) { return length(p - u[U_TAIL + 3].xyz) - u[U_BODY2].w; }
float earLB(float3 p, U u, int i) {
    int o = U_EAR + i * 3;
    return length(p - (u[o].xyz + u[o + 1].xyz + u[o + 2].xyz) / 3.0) - u[o].w;
}
constant float EARPAD = 0.052;
float dEar(float3 p, U u, int i) {
    // Fork form: a rounded cone (user direction 2026-12-31: cone with a
    // rounded tip, shorter and cuter; triangular ears felt angular).
    // A/B set the base (centre M, radius 0.50*|B-A|), T is the tip centre
    // with radius 0.042*H*E (widened 2027-01-01: ears read skinny),
    // so the silhouette is smooth from every
    // angle and the near ear cannot collapse into the skull at 3/4 the
    // way the crossed triangles did. Exact rounded-cone SDF (iq).
    int o = U_EAR + i * 3; float3 A = u[o].xyz, B = u[o + 1].xyz, T = u[o + 2].xyz;
    float3 a = (A + B) * 0.5, ba = T - a;
    float r1 = 0.50 * length(B - A), r2 = 0.042 * u[U_BODY2].y;
    float l2 = dot(ba, ba), rr = r1 - r2, a2 = l2 - rr * rr, il2 = 1.0 / l2;
    float3 pa = p - a; float y = dot(pa, ba), z = y - l2;
    float3 q = pa * l2 - ba * y;
    float x2 = dot(q, q), y2 = y * y * l2, z2 = z * z * l2;
    float k = sign(rr) * rr * rr * x2;
    if (sign(z) * a2 * z2 > k) return sqrt(x2 + z2) * il2 - r2;
    if (sign(y) * a2 * y2 < k) return sqrt(x2 + y2) * il2 - r1;
    return (sqrt(x2 * a2 * il2) + y * rr) * il2 - r1;
}

/// 項圈：離頭一樣遠、沿著身體表面鼓起來的一圈。身體多粗它就多大，所以不會浮起來。under 是到墊在下面那一層的距離
float dBand(float3 p, U u, float under) {
    float r = u[U_BELLF].w * 0.75;
    float2 q = float2(under - u[U_BELLF].w, abs(length(p - u[U_BAND].xyz) - u[U_BAND].w) - u[U_BANDN].w) + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
/// 項圈底下墊的是軀幹和肩膀。手臂離開軀幹就不算，舉手時才不會在手上也套一圈
float dUnder(float torso, float body) { return max(body, torso - 0.045); }
float dBell(float3 p, U u) { return u[U_COLLAR].w > 1.5 ? length(p - u[U_BELL].xyz) - u[U_BELL].w : 1e3; }

// ---- 每一格碰得到的部位 ----
#define M_TORSO 1u
#define M_LEG 2u
#define M_TAIL 32u
#define M_SKULL 64u
#define M_EAR 128u
#define M_COLLAR 512u
#define M_HEAD (M_SKULL | M_EAR | M_EAR << 1)
constant float FAR = 1e3;

/// 只算 mask 裡的部位，其他當作很遠
float mapD(float3 p, U u, uint mask) {
    float t, torso = mask & M_TORSO ? dSpine(p, u, t) : FAR, body = torso;
    for (uint i = 0; i < 4; i++) if (mask & (M_LEG << i)) {
        // legLB <= dLeg and smin is monotone: if even the bound cannot
        // beat body, the leg's 2 capsules + toe cannot change the result.
        if (smin(torso, legLB(p, u, int(i)), 0.05) < body) body = min(body, smin(torso, dLeg(p, u, i, t), 0.05));
    }
    float under = body;
    if (mask & M_TAIL) {
        // Tail bounding sphere (centre u[U_TAIL+3], radius U_BODY2.w from
        // Rig): lb <= dTail and smin is monotone, so when even lb cannot
        // beat body the 7 capsule distances cannot change the result.
        if (smin(torso, tailLB(p, u), 0.035) < body) body = min(body, smin(torso, dTail(p, u, t), 0.035));
    }
    if (mask & M_COLLAR) body = min(body, min(dBand(p, u, dUnder(torso, under)), dBell(p, u)));
    if (!(mask & M_HEAD)) return body;
    float hb = length(p - u[U_HEAD].xyz) - u[U_BODY2].x;
    if (hb > body) return body;
    float head = mask & M_SKULL ? dSkull(toHead(p, u)) * u[U_BODY].x : FAR, ear = FAR;
    for (uint i = 0; i < 2; i++) if (mask & (M_EAR << i)) {
        // Bounding sphere (radius in the first ear point's w, from Rig):
        // lb <= dEar, and past these thresholds the ear cannot change the
        // smin result below, so skip the cone distance.
        float lb = earLB(p, u, int(i));
        if (lb < head + 0.03 && (head < body + 0.02 || lb < body + 0.02)) ear = min(ear, dEar(p, u, i));
    }
    return smin(body, smin(head, ear, 0.03), 0.012);
}

/// 視線是平行的，所以到部位的距離不會小於畫面上的距離。c 是這一格的中心，near、far 是碰得到的部位在視線上的範圍
struct Tile {
    float2 c; float3 X, V, F, T; float nearT, farT; uint mask;
    float3 flat(float3 p) thread const { float3 d = p - T; return float3(dot(X, d), dot(V, d), dot(F, d) + 2.2); }
    /// 部位的一節：離這一格不到 reach 就要算
    void bone(uint bit, float3 a, float3 b, float r, float reach) thread {
        float3 A = flat(a), B = flat(b); float2 pa = c - A.xy, ba = B.xy - A.xy;
        float d = length(pa - ba * clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0)) - r;
        if (d < reach) mask |= bit;
        nearT = min(nearT, min(A.z, B.z) - r); farT = max(farT, max(A.z, B.z) + r);
    }
};
/// 離這一格的中心不到 reach 的部位。每個部位多留的那一點，是平滑融合會多長出來的厚度
void gather(thread Tile& t, U u, float reach) {
    float H = u[U_BODY].x, th = u[U_BODY].w;
    float3 h = u[U_HEAD].xyz;
    for (int i = 0; i < 2; i++) t.bone(M_TORSO, u[U_SPINE + i].xyz, u[U_SPINE + i + 1].xyz, max(u[U_SPINE + i].w, u[U_SPINE + i + 1].w) + 0.034, reach);
    t.bone(M_TORSO, u[U_SPINE + 2].xyz, h - (u[U_HF].xyz + u[U_HU].xyz) * (0.07 * H), 0.098 * u[U_BODY2].z + 0.034, reach);
    for (int i = 0; i < 4; i++) {
        int o = U_LEG + i * 3; float3 paw = u[o + 2].xyz;
        for (int k = 0; k < 2; k++) t.bone(M_LEG << i, u[o + k].xyz, u[o + k + 1].xyz, max(u[o + k].w, u[o + k + 1].w) + 0.014, reach);
        t.bone(M_LEG << i, paw, paw + float3(0.012, 0, -0.002) * th, 0.057 * th + 0.014, reach * 1.14);
    }
    for (int i = 0; i < TAILN - 1; i++) t.bone(M_TAIL, u[U_TAIL + i].xyz, u[U_TAIL + i + 1].xyz, max(u[U_TAIL + i].w, u[U_TAIL + i + 1].w), reach);
    t.bone(M_SKULL, h, h, 0.31 * H, reach);
    for (int i = 0; i < 2; i++) {
        int o = U_EAR + i * 3; float3 A = u[o].xyz, B = u[o + 1].xyz, P = u[o + 2].xyz, m = (A + B + P) / 3.0;
        t.bone(M_EAR << i, m, m, max(length(A - m), max(length(B - m), length(P - m))) + EARPAD * u[U_BODY2].y + 0.036, reach);
    }
    if (u[U_COLLAR].w > 0.5) {   // 項圈的形狀要用到軀幹
        float3 c = u[U_BANDC].xyz, b = u[U_BELL].xyz;
        t.bone(M_COLLAR | M_TORSO, c, c, u[U_BANDC].w, reach);
        if (u[U_COLLAR].w > 1.5) t.bone(M_COLLAR | M_TORSO, b, b, u[U_BELL].w, reach);
    }
}

struct VOut { float4 pos [[position]]; uint mask [[flat]]; uint ground [[flat]]; float2 range [[flat]]; };
constant float TILE = 20;   // 一格幾像素，要跟 Renderer.tile 一致
vertex VOut vmain(uint id [[vertex_id]], uint n [[instance_id]], U u [[buffer(0)]]) {
    float2 size = u[U_VIEW].xy; float upp = u[U_VIEW].z; uint cols = uint(ceil(size.x / TILE));
    float2 a = float2(n % cols, n / cols) * TILE, b = min(a + TILE, size), px = float2(id & 1 ? b.x : a.x, id & 2 ? b.y : a.y);
    VOut o; o.pos = float4(px.x / size.x * 2.0 - 1.0, 1.0 - px.y / size.y * 2.0, 0, 1);
    float sb = u[U_CAM].x, cb = u[U_CAM].y, half_ = length(b - a) * 0.5 * upp;
    float2 c = (a + b - size) * 0.5 * upp;
    Tile t; t.X = u[U_EX].xyz; t.V = u[U_EY].xyz * sb + u[U_EZ].xyz * cb; t.F = u[U_EY].xyz * cb - u[U_EZ].xyz * sb; t.T = u[U_T].xyz;
    t.c = float2(c.x, -c.y) + u[U_CAM].zw; t.nearT = 1e9; t.farT = -1e9; t.mask = 0;
    // 外框的寬度，加上兩個部位會互相融合的距離（最多 0.05 + 0.0125）
    gather(t, u, half_ + u[U_EX].w + u[U_EY].w + upp * 2.0 + 0.075);
    o.mask = t.mask; o.range = float2(t.nearT - 0.05, t.farT + 0.1);
    // 影子看的是地面上那一點，在畫面上比較高
    t.c.y += 0.07 * cb; t.mask = 0; gather(t, u, half_ + 0.17 + 0.075);
    o.ground = t.mask;
    if (!(o.mask | o.ground)) o.pos = float4(0, 0, 0, 1);   // 什麼都碰不到，整格縮成一點
    return o;
}

// ---- 花紋：每個部位一張貼圖（Coat.swift 畫的）----
typedef texture2d_array<float> Tex;
constexpr sampler smp(coord::normalized, address::repeat, filter::linear, mip_filter::linear);
float3 coat(Tex tx, int part, float2 uv, float lod) {
    // 要跟 Coat.canvas 一致
    float4 r = part == 0 ? float4(-0.1, 1.72, -180, 360) : part == 1 ? float4(-180, 360, -90, 180)
             : part >= 7 ? float4(0, 1, -1, 2) : part == 6 ? float4(0, 1, -180, 360) : float4(-0.1, 1.2, -180, 360);
    float2 t = float2((uv.x - r.x) / r.y, (uv.y - r.z) / r.w);
    if (part != 1) t.x = clamp(t.x, 0.01, 0.99);
    if (part == 1 || part >= 7) t.y = clamp(t.y, 0.01, 0.99);
    return tx.sample(smp, float2(t.x, 1.0 - t.y), uint(part), level(lod)).rgb;
}

float3 face(float3 c, float3 q, U u, float px) {
    // Fork form variant C: plain yellow oval ring eyes at 175% of the
    // previous size, placed higher, on the tangent plane at each eye
    // centre (readable front, 3/4 and profile), otherwise blank face.
    // Base radii (0.049, 0.0578) x eye scale 1.5 = (0.0735, 0.0867);
    // ring half-width 0.0097 x 1.5 = 0.0146.
    // Happy/closed lids, dizzy spiral and the open meow mouth stay.
    float open = u[U_T].w, happy = u[U_HF].w, mouth = u[U_HL].w, dizzy = u[U_FACE].z;
    float3 ink = float3(0.13, 0.10, 0.10);
    float aa = px * 0.75, es = u[U_BODY].y, ae = aa / es;
    for (int s = -1; s <= 1; s += 2) {
        float3 cen = float3(0.118, 0.120 * s, 0.010) + float3(0, u[U_FACE].x, u[U_FACE].y) * 0.35;
        float3 n = normalize(cen);
        float3 t1 = normalize(cross(n, float3(0, 0, 1)));
        float3 t2 = cross(n, t1);
        float3 rel = q - cen;
        float2 e = float2(dot(rel, t1), dot(rel, t2)) / es;
        float vis = smoothstep(-0.055, -0.015, dot(rel, n));
        float3 iris = dizzy > 0.5 ? float3(1.0) : u[s > 0 ? U_EYE : U_EYER].rgb;
        // A hollow ring reads only by eye-vs-fur contrast, and several
        // template eye colours sit almost on their fur (orange eye on
        // orange fur: WCAG 1.22, dE 9.5; tortie/calico orange side
        // 1.12-1.18 -- sim_eye_contrast.py). The original filled iris +
        // pupil never had this problem. A thin ink edge under the ring
        // (and the lid arcs) defines it on light/mid fur and is nearly
        // invisible on the approved black starter (ink vs #17171B fur:
        // WCAG 1.04), so the approved form is unchanged.
        if (happy > 0.5) {
            float d = abs(length(e - float2(0, -0.015)) - 0.030) - 0.006;
            float m = step(-0.008, e.y) * vis;
            c = mix(c, ink, (1.0 - smoothstep(-ae, ae, d - 0.003)) * m);
            c = mix(c, iris, (1.0 - smoothstep(-ae, ae, d)) * m);
        } else if (open < 0.22) {
            float d = abs(length(e - float2(0, 0.027)) - 0.034) - 0.006;
            float m = step(e.y, 0.010) * vis;
            c = mix(c, ink, (1.0 - smoothstep(-ae, ae, d - 0.003)) * m);
            c = mix(c, iris, (1.0 - smoothstep(-ae, ae, d)) * m);
        } else {
            float2 er = float2(0.049, 0.0578 * open);
            float d = (length(e / er) - 1.0) * min(er.x, er.y);
            if (dizzy > 0.5) {
                float a = atan2(e.y, e.x), r = length(e);
                c = mix(c, ink, smoothstep(0.1, 0.5, sin(r * 210.0 - a * s + u[U_VIEW].w * 9.0)) * step(d, 0.0) * vis);
            }
            c = mix(c, ink, (1.0 - smoothstep(-ae, ae, abs(d) - 0.0136)) * vis);
            c = mix(c, iris, (1.0 - smoothstep(-ae, ae, abs(d) - 0.0097)) * vis);
        }
    }
    if (mouth > 0.08) {
        float2 f = q.yz;
        float2 mc = f - float2(0, -0.088 - 0.012 * mouth);
        float md = (length(mc / float2(0.030 + 0.012 * mouth, 0.036 * mouth + 0.004)) - 1.0) * 0.02;
        c = mix(c, float3(0.42, 0.13, 0.15), 1.0 - smoothstep(-aa, aa, md));
        float td = max(length((mc - float2(0, -0.020 * mouth)) / float2(1.2, 1)) - 0.018 * mouth, md);
        c = mix(c, float3(0.95, 0.55, 0.56), 1.0 - smoothstep(-aa, aa, td));
    }
    return c;
}

/// 項圈和鈴鐺的顏色蓋上去。dh 是到頭骨表面的距離：fork 的胖臉頰（伸到
/// 0.247H，超過項圈球面 0.24H）在睡覺/舔毛低頭時會伸進項圈的殼裡，
/// 不擋的話項圈顏色會塗到臉頰上（sim_collar.py：chibi 睡/舔毛約 6%
/// 殼在頭骨裡）。dh≈0 的是臉頰表面，不塗；真正的項圈 dh≥0.01 不受影響
float3 collar(float3 c, float3 p, U u, float px, float torso, uint mask, float dh) {
    // 光線停在離表面一點點的地方，所以 0.003 以內都算碰到
    float body = torso, aa = max(px, 0.002), vis = smoothstep(0.002, 0.010, dh);
    for (uint i = 0; i < 4; i++) if (mask & (M_LEG << i)) { float t; if (smin(torso, legLB(p, u, int(i)), 0.05) < body) body = min(body, smin(torso, dLeg(p, u, i, t), 0.05)); }
    float band = dBand(p, u, dUnder(torso, body)) - 0.003, bell = dBell(p, u) - 0.003;
    float3 col = u[U_COLLAR].rgb;
    // 上下兩邊壓深一點，才看得出是一條有厚度的帶子
    float h = abs(length(p - u[U_BAND].xyz) - u[U_BAND].w) / u[U_BANDN].w;
    c = mix(c, col * mix(1.0, 0.62, smoothstep(0.62, 0.95, h)), (1.0 - smoothstep(0.0, aa, band)) * vis);
    if (bell < aa) {
        // f 是開口朝的方向，n 是上面
        float3 q = (p - u[U_BELL].xyz) / u[U_BELL].w, f = u[U_BELLF].xyz, s = normalize(cross(u[U_BANDN].xyz, f)), n = cross(f, s);
        float up = dot(q, n);
        float2 e = float2(max(abs(dot(q, s)) - 0.40, 0.0), up + 0.24);
        float3 gold = u[U_BELLC].rgb; gold = mix(pow(gold, 1.6) * 0.9, gold, smoothstep(-0.7, 0.2, up));   // 下半部深一點
        gold = mix(gold, float3(0.25, 0.15, 0.10), (1.0 - smoothstep(-aa, aa, (length(e) - 0.16) * u[U_BELL].w)) * step(0.0, dot(q, f)));
        c = mix(c, gold, (1.0 - smoothstep(0.0, aa, bell)) * vis);
    }
    return c;
}

/// 在圓頭上離骨頭起點多遠：0 是圓頭的邊，1 是最尾端
float capAt(float3 p, float4 a, float3 b) { return clamp(dot(normalize(a.xyz - p), normalize(b - a.xyz)), 0.0, 1.0); }

float3 material(float3 p, U u, Tex tx, float px, uint mask) {
    // 貼圖可能少了最大的那一層（Coat.texture），扣掉才會取到同一層
    float lod = max(0.0, log2(px * 800.0) - 0.6 - log2(1024.0 / float(tx.get_width())));
    float us = 0, dT = FAR; float3 c = float3(0);
    if (mask & M_TORSO) {
    dT = dSpine(p, u, us);
    // 屁股和胸口的圓頭整塊的 us 都一樣，改用貼圖外側留給畫筆的那一段（Coat.margins），才分得出上下左右
    if (us <= 0.0) us = -0.015 - 0.07 * capAt(p, u[U_SPINE], u[U_SPINE + 1].xyz);
    else if (us == 1.0) us = 1.605 - 0.09 * (0.5 + 0.5 * dot(normalize(p - u[U_SPINE + 2].xyz), normalize(u[U_HEAD].xyz - u[U_SPINE + 2].xyz)));
    // 軀幹：u 沿脊椎（0 臀 1 肩 1.4 後腦），v 繞身體的角度（0 背脊、+90 左側、180 肚子）
    float3 a = us < 0.5 ? u[U_SPINE].xyz : (us < 1.0 ? u[U_SPINE + 1].xyz : u[U_SPINE + 2].xyz);
    float3 b = us < 0.5 ? u[U_SPINE + 1].xyz : (us < 1.0 ? u[U_SPINE + 2].xyz : u[U_HEAD].xyz);
    float3 ax = normalize(b - a + float3(1e-4, 0, 0));
    float3 up = normalize(cross(ax, float3(0, 1, 0))), lf = cross(up, ax);
    float3 r = p - a; r -= ax * dot(r, ax);
    c = coat(tx, 0, float2(us, atan2(dot(r, lf), dot(r, up)) * 180.0 / M_PI_F), lod);
    }

    float bl = 1e9, bu = 0; int bi = 0;
    // A leg only matters through bl and the bl < dT + 0.02 branch below
    // (later uses are min(dT, bl)): legLB >= min(bl, dT + 0.02) means it
    // can neither lower bl usefully nor flip that branch, so skip it.
    // (Previously the first masked leg was always computed, bl = 1e9.)
    for (int i = 0; i < 4; i++) if (mask & (M_LEG << i)) { if (legLB(p, u, i) >= min(bl, dT + 0.02)) continue; float t, d = dLeg(p, u, i, t); if (d < bl) { bl = d; bu = t; bi = i; } }
    if (bl < dT + 0.02) {
        int o = U_LEG + bi * 3; bool lower = bu > 0.5;
        float3 s = u[o + (lower ? 1 : 0)].xyz, k = u[o + (lower ? 2 : 1)].xyz, d = normalize(k - s), q = p - s;
        q -= d * dot(q, d);
        float side = (bi % 2 == 0) ? 1.0 : -1.0;
        // 大腿根和腳掌也是
        if (bu <= 0.0) bu = -0.015 - 0.07 * capAt(p, u[o], u[o + 1].xyz);
        else if (bu >= 1.0) bu = 1.015 + 0.07 * (0.5 + 0.5 * dot(normalize(p - u[o + 2].xyz - float3(0.012, 0, -0.002) * u[U_BODY].w), d));
        else bu = clamp(bu, 0.01, 0.99);
        float3 lc = coat(tx, 2 + bi, float2(bu, atan2(q.x, q.y * side) * 180.0 / M_PI_F), lod);
        c = mix(c, lc, smoothstep(-0.006, 0.006, dT - bl));
    }
    // Tail colour needs tl < min(dT, bl) + 0.02 and body below takes
    // min(min(dT, bl), tl): if tailLB already clears that threshold the
    // true tl does too, so leaving tl = 1e9 changes nothing.
    float tu = 0, tl = 1e9;
    if ((mask & M_TAIL) && tailLB(p, u) < min(dT, bl) + 0.02) tl = dTail(p, u, tu);
    if (tl < min(dT, bl) + 0.02) c = mix(c, coat(tx, 6, float2(tu, 0), lod), smoothstep(-0.006, 0.006, min(dT, bl) - tl));

    if (!(mask & M_HEAD)) return mask & M_COLLAR ? collar(c, p, u, px, dT, mask, FAR) : c;
    float3 q = toHead(p, u);
    float dh = dSkull(q) * u[U_BODY].x;
    float body = min(min(dT, bl), tl);
    // An ear only matters via de = min(de0, de1) against body + 0.01,
    // dh + 0.01 and 0.004 (face), plus picking the nearer ear inside
    // the de < dh + 0.01 branch. If earLB clears all three thresholds
    // the true distance does too and FAR behaves identically in every
    // comparison, so skip the cone distance.
    float de0 = FAR, de1 = FAR;
    if (mask & M_EAR) { float lb = earLB(p, u, 0); if (!(lb > max(body, dh) + 0.01 && lb > 0.004)) de0 = dEar(p, u, 0); }
    if (mask & (M_EAR << 1)) { float lb = earLB(p, u, 1); if (!(lb > max(body, dh) + 0.01 && lb > 0.004)) de1 = dEar(p, u, 1); }
    float de = min(de0, de1);
    if (min(dh, de) < body + 0.01) {
        float3 dir = normalize(q);
        float3 hc = coat(tx, 1, float2(atan2(dir.y, dir.x), asin(clamp(dir.z, -1.0, 1.0))) * 180.0 / M_PI_F, lod);
        if (q.x > -0.05 && de > 0.004) hc = face(hc, q, u, px / u[U_BODY].x);
        if (de < dh + 0.01) {
            int s = de0 < de1 ? 0 : 1, o = U_EAR + s * 3;
            float3 A = u[o].xyz, B = u[o + 1].xyz, T = u[o + 2].xyz, mid = (A + B) * 0.5;
            float3 ab = normalize(B - A), nr = normalize(cross(B - A, T - A)) * (s == 0 ? 1.0 : -1.0);
            float3 ht = normalize(cross(nr, ab)); if (dot(ht, T - mid) < 0.0) ht = -ht;
            float eu = clamp(dot(p - mid, ht) / dot(T - mid, ht), 0.0, 1.0);
            float ctr = dot(T - mid, ab) * eu;
            float w = (dot(p - mid, ab) - ctr) / (length(B - A) * 0.50 * (1.0 - eu) + 0.042 * u[U_BODY2].y);   // cone radius at eu
            float3 ec = coat(tx, 7 + s, float2(eu, clamp(w, -1.0, 1.0)), lod);
            // Fork form: no pink inner ear, ear stays coat colour
            hc = mix(hc, ec, smoothstep(-0.008, 0.004, dh - de));
        }
        c = mix(c, hc, smoothstep(-0.006, 0.004, body - min(dh, de)));
    }
    if (mask & M_COLLAR) c = collar(c, p, u, px, dT, mask, dh);
    return c;
}

fragment float4 fmain(VOut in [[stage_in]], U u [[buffer(0)]], Tex tx [[texture(0)]]) {
    float2 px = in.pos.xy; float upp = u[U_VIEW].z;
    float sb = u[U_CAM].x, cb = u[U_CAM].y;
    float2 s = float2((px.x - u[U_VIEW].x * 0.5) * upp, -(px.y - u[U_VIEW].y * 0.5) * upp) + u[U_CAM].zw;
    float3 X = u[U_EX].xyz, Y = u[U_EY].xyz, Z = u[U_EZ].xyz, T = u[U_T].xyz;
    float3 vup = Y * sb + Z * cb, fwd = Y * cb - Z * sb;
    float3 ro = X * s.x + vup * s.y + T - fwd * 2.2;

    uint mask = in.mask;
    float t = in.range.x, prev = 1e9, m = 1e9, tm = 0, edge = 1e9; bool falling = false, hit = false;
    for (int i = 0; mask && i < 72 && t < in.range.y; i++) {
        float d = mapD(ro + fwd * t, u, mask);
        if (d < 0.0012) { hit = true; t += d - 0.0006; break; }   // 停在固定的深度，格子之間才不會有接縫
        if (d < m) { m = d; tm = t; }
        if (d < prev) falling = true; else if (falling) { edge = min(edge, prev); falling = false; }
        prev = d; t += max(d * 0.85, 0.003);
    }
    float ink = u[U_EX].w, border = u[U_EY].w;
    float3 inkC = u[U_INK].rgb;

    if (hit) {
        float3 p = ro + fwd * t; float2 e = float2(1, -1) * 0.0025;
        float3 N = normalize(e.xyy * mapD(p + e.xyy, u, mask) + e.yyx * mapD(p + e.yyx, u, mask) + e.yxy * mapD(p + e.yxy, u, mask) + e.xxx * mapD(p + e.xxx, u, mask));
        float3 L = normalize(X * -0.45 + Y * -0.55 + Z * 0.80);
        float3 c = material(p, u, tx, upp, mask);
        float lum = dot(c, float3(0.3, 0.6, 0.1)), nl = dot(N, L);
        c *= mix(float3(0.80, 0.79, 0.86), float3(1), smoothstep(-0.20, 0.10, nl));
        c += (1.0 - lum) * 0.085 * smoothstep(0.35, 0.95, nl);
        c = mix(c, mix(inkC, c, 0.10), 1.0 - smoothstep(ink * 0.75 - upp * 0.5, ink * 0.75 + upp * 0.5, edge));
        return float4(c, 1);
    }
    // 沒打中：外框（深色細線 + 白色貼紙邊）與地面陰影
    float total = ink + border;
    float a = 0; float3 c = float3(1);
    if (m < total + upp * 2.0) {
        float w = max(m, upp);
        for (int i = 0; i < 5; i++) {
            float d1 = mapD(ro + fwd * (tm - w), u, mask), d2 = mapD(ro + fwd * (tm + w), u, mask);
            if (d1 < m) { m = d1; tm -= w; } else if (d2 < m) { m = d2; tm += w; }
            w *= 0.5;
        }
        a = 1.0 - smoothstep(total - upp * 0.5, total + upp * 0.5, m);
        c = mix(inkC, float3(1), smoothstep(ink - upp * 0.5, ink + upp * 0.5, m));
        if (m < upp) c = mix(material(ro + fwd * tm, u, tx, upp, mask), c, clamp(m / upp, 0.0, 1.0));
    }
    float sh = 0;
    if (a < 0.999 && in.ground) {
        // 光線與地面 z=0 的交點
        float gy = s.y / sb;
        float3 g = X * s.x + Y * gy + Z * 0.07 + T;
        sh = u[U_EZ].w * (1.0 - smoothstep(-0.03, 0.17, mapD(g, u, in.ground)));
    }
    float outA = a + sh * (1.0 - a);
    return float4(c * a, outA);
}
"""
