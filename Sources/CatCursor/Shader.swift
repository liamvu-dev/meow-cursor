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
#define U_BASE 59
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

// ---- 每一格碰得到的部位 ----
#define M_TORSO 1u
#define M_LEG 2u
#define M_TAIL 32u
#define M_SKULL 64u
#define M_EAR 128u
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

/// 在圓頭上離骨頭起點多遠：0 是圓頭的邊，1 是最尾端
float capAt(float3 p, float4 a, float3 b) { return clamp(dot(normalize(a.xyz - p), normalize(b - a.xyz)), 0.0, 1.0); }

float3 material(float3 p, U u, float px, uint mask) {
    // One fixed black cat: solid base colour everywhere, face drawn on
    // the head. (The per-part coat texture went with the paint editor.)
    float3 c = u[U_BASE].rgb;
    if (!(mask & M_HEAD)) return c;
    float3 q = toHead(p, u);
    float dh = dSkull(q) * u[U_BODY].x;
    float de = FAR;
    if (mask & M_EAR) de = min(de, dEar(p, u, 0));
    if (mask & (M_EAR << 1)) de = min(de, dEar(p, u, 1));
    if (q.x > -0.05 && de > 0.004 && dh < 0.01) c = face(c, q, u, px / u[U_BODY].x);
    return c;
}

fragment float4 fmain(VOut in [[stage_in]], U u [[buffer(0)]]) {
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
        float3 c = material(p, u, upp, mask);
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
        if (m < upp) c = mix(material(ro + fwd * tm, u, upp, mask), c, clamp(m / upp, 0.0, 1.0));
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
