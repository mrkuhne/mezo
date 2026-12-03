// Living scene (mezo-r36n9.247.1). One room in "art pixels". A point in the room is (x, height, depth from the back wall);
// on screen y = wall + depth - height. Light is computed per art pixel and dithered, so it stays pixel art.
#include <metal_stdlib>
using namespace metal;

struct Frame {
    float4 view;     // width, height, top, where the floor starts (art pixels)
    float4 cam;      // x, y, seconds, drops on
    float4 sun;      // sideways drift, drop, power, moon (0/1)
    float4 sunCol, amb, sky, top, mid, low;
    float4 air;      // cloud, rain, snow, fog
    float4 more;     // wind, lightning, night, lamps
    float4 disc;     // sun or moon on the sky: x, y, radius, strength
    float4 win[2];   // x, y, w, h
    float4 count;    // lights, boxes
    float4 scape;    // open air (0/1), horizon line, houses on the horizon (0/1), -
};
struct Light { float4 pos; float4 col; };          // xyz + radius, rgb
struct Box { float4 lo; float4 hi; };
struct Quad { float4 rect, uv, k, misc, col; };    // k: parallax top/bottom, base line, steps; misc: kind, flip, sway, phase

struct V { float4 pos [[position]]; float2 px; float2 art; uint id [[flat]]; };

vertex V living_v(uint v [[vertex_id]], uint i [[instance_id]], constant Frame &f [[buffer(0)]], constant Quad *q [[buffer(1)]]) {
    float2 c = float2(v & 1, v >> 1);
    Quad a = q[i];
    float k = mix(a.k.x, a.k.y, c.y);
    float2 art = a.rect.xy + c * a.rect.zw;
    float2 s = art + f.cam.xy * k;
    V o;
    o.pos = float4(s.x / f.view.x * 2 - 1, 1 - (s.y - f.view.z) / f.view.y * 2, 0, 1);
    o.px = float2(a.misc.y > 0 ? 1 - c.x : c.x, c.y) * a.rect.zw;
    o.art = art; o.id = i;
    return o;
}

constant float bayer[16] = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 };
static float dith(float2 c) { int2 i = int2(c) & 3; return (bayer[i.y * 4 + i.x] + .5) / 16; }
static float steps(float v, float2 c, float n) { return floor(saturate(v) * n + dith(c)) / n; }
static float hash(float2 p) { p = fract(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
static float noise(float2 p) {
    float2 i = floor(p), u = fract(p); u = u * u * (3 - 2 * u);
    return mix(mix(hash(i), hash(i + float2(1, 0)), u.x), mix(hash(i + float2(0, 1)), hash(i + float2(1, 1)), u.x), u.y);
}
static float fbm(float2 p) { return noise(p) * .55 + noise(p * 2.1 + 7) * .3 + noise(p * 4.3 + 3) * .15; }

/// How much of the sunlight coming through the windows reaches this point.
static float through(constant Frame &f, float3 p) {
    if (f.scape.x > .5) return 1;                               // outside: the sun reaches everything
    if (p.z < 5) return 0;
    float2 w = float2(p.x - f.sun.x * p.z, f.view.w - (p.y + f.sun.y * p.z));   // where the ray crosses the wall
    float soft = 1 + p.z * .02, r = 0;
    for (int i = 0; i < 2; i++) {
        float4 a = f.win[i];
        float2 e = min(w - a.xy, a.xy + a.zw - w);
        float in = saturate(e.x / soft + .5) * saturate(e.y / soft + .5);
        in *= saturate((abs(w.x - a.x - a.z * .5) - 1.5) / soft + .5) * saturate((abs(w.y - a.y - 24) - 1.5) / soft + .5);
        r = max(r, in);
    }
    return r;
}
static float shaded(constant Frame &f, constant Box *b, float3 p) {
    float3 d = normalize(float3(-f.sun.x, f.sun.y, -1));
    for (int i = 0; i < int(f.count.y); i++) {
        float3 lo = b[i].lo.xyz, hi = b[i].hi.xyz;
        if (all(p > lo - 2) && all(p < hi + 2)) continue;       // its own body
        float3 u = (lo - p) / d, v = (hi - p) / d, n = min(u, v), x = max(u, v);
        float t0 = max(max(n.x, n.y), n.z), t1 = min(min(x.x, x.y), x.z);
        if (t1 > max(t0, 0.5)) return 0.0;
    }
    return 1;
}
static float3 lit(constant Frame &f, constant Light *l, constant Box *b, float3 p, float3 n, float2 cell) {
    float3 c = f.amb.rgb * (.9 + .14 * n.y);
    if (f.scape.x > .5) c += (f.sky.rgb * .9 + f.more.y * float3(.55, .62, .8)) * (.5 + .5 * saturate(n.y + .3));
    else for (int i = 0; i < 2; i++) {                           // soft light of the sky in each window
        if (f.win[i].z <= 0) continue;
        float3 L = float3(f.win[i].x + f.win[i].z * .5, f.view.w - f.win[i].y - f.win[i].w * .5, 0) - p;
        float a = saturate(1 - length(L * float3(1, .8, .75)) / 125) * mix(.35, 1.0, saturate(p.z / 14));
        c += f.sky.rgb * steps(a, cell, 9) * (.6 + .4 * dot(n, normalize(L + float3(0, 1, 8))));
        c += f.more.y * float3(.55, .62, .8) * a;
    }
    if (f.sun.z > .01) {
        float t = steps(through(f, p), cell, 4);
        if (t > 0) t *= shaded(f, b, p);
        c += f.sunCol.rgb * f.sun.z * t * max(.42, dot(n, normalize(float3(-f.sun.x, f.sun.y, -1))));
    }
    for (int i = 0; i < int(f.count.x); i++) {
        float3 L = l[i].pos.xyz - p; float dist = length(L);
        float a = steps(pow(saturate(1 - dist / l[i].pos.w), 1.3), cell, 8);
        c += l[i].col.rgb * a * (.5 + .5 * dot(n, L / max(dist, 1.0)));
    }
    return c;
}

/// What is outside. `c` is a whole art pixel; both windows look at the same landscape.
static float3 outside(constant Frame &f, float2 c, float2 glass) {
    float t = f.cam.z, wind = f.more.x, night = f.more.z;
    float2 shift = f.cam.xy;
    float3 day = saturate(f.amb.rgb * 1.15 + f.sky.rgb * .45);
    bool open = f.scape.x > .5;
    float y = open ? c.y / max(8.0, f.scape.y - 6) : (c.y - 60) / 56;
    if (open) c.y += 107 - f.scape.y;                          // outside, the landscape sits on the horizon line
    float g = steps(y, c, 9);
    float3 col = g < .5 ? mix(f.top.rgb, f.mid.rgb, g * 2) : mix(f.mid.rgb, f.low.rgb, g * 2 - 1);
    float2 far = floor(c + shift * .25);
    float s = hash(far + 3);
    if (s > .972) col += float3(.8, .85, 1) * night * (1 - f.air.x) * (.55 + .45 * sin(t * (1 + s * 2) + s * 900)) * (1 - f.air.w);
    float r = length(far + .5 - f.disc.xy);
    float glow = steps(saturate(1 - r / (f.disc.z * (open ? 3.0 : 4.0))), c, 6) * (open ? .7 : 1.0);
    col += f.sunCol.rgb * glow * .55 * f.disc.w;
    if (r < f.disc.z) col = mix(col, saturate(f.sunCol.rgb * 1.25 + .15), f.disc.w);
    if (f.sun.w > .5 && length(far + float2(2.5, 1.5) - f.disc.xy) < f.disc.z - 1.5) col = mix(col, f.mid.rgb, .5 * f.disc.w);
    // clouds
    float2 cp = float2(far.x * .035 + t * (.02 + wind * .12), far.y * .075);
    float cl = fbm(cp) + f.air.x * .52 - .72;
    if (cl > 0) {
        float3 cc = mix(float3(1, .98, .97), float3(.62, .66, .74), saturate(f.air.x)) * (day * .85 + .1);
        cc = mix(cc, f.low.rgb, .35); cc *= cl > .16 ? .86 : 1.0;
        col = mix(col, cc, steps(cl * 5, c, 3) * .9);
    }
    float3 fogc = (day * .62 + .14) * float3(.96, .99, 1.05);
    float snow = f.air.z;
    // far hills
    float2 h1 = floor(c + shift * .7);
    float ridge = 97 + 4 * sin(h1.x * .06 + 1) + 2.5 * sin(h1.x * .17);
    if (h1.y > ridge) {
        col = mix(f.low.rgb * .75, float3(.30, .42, .56) * day, .62);
        if (snow > .5 && h1.y < ridge + 5 + 3 * noise(h1 * .4)) col = day * float3(.86, .91, 1.0);
    }
    col = mix(col, fogc, f.air.w * .93);
    // fir trees that bend in the wind, houses and ground
    float2 h2 = floor(c + shift * 1.6);
    float gy = 109 + 2 * sin(h2.x * .08);
    for (int i = -1; i <= 1; i++) {
        float id = floor(h2.x / 9) + i, cx = id * 9 + 4.5 + 3 * hash(float2(id, 1)), th = 11 + 8 * hash(float2(id, 5));
        float up = gy - h2.y;
        if (up > 0 && up < th && hash(float2(id, 9)) > .3) {
            float bend = round(wind * (1.2 + sin(t * 3.1 + id)) * up / th * 1.6);
            float wide = (1 - up / th) * 4.2 * (.65 + .35 * fract(up / 4));
            if (abs(h2.x - cx - bend) < wide) {
                col = float3(.16, .34, .31) * (day * .9 + .1) * (h2.x < cx + bend ? 1.25 : .9);
                if (snow > .5 && fract(up / 4) < .4) col = day * float3(.86, .92, 1);
            }
        }
    }
    float2 hs = h2 - float2(h2.x < 110 ? 33 : 195, 112);
    if (open && f.scape.z < .5) hs = float2(99);
    if (abs(hs.x) < 7 && hs.y < 0 && hs.y > -8) {
        col = float3(.85, .72, .56) * (day * .9 + .08);
        if (abs(abs(hs.x) - 3) < 1.1 && abs(hs.y + 4.5) < 1.6) col = mix(float3(.25, .32, .45) * day, float3(1, .8, .38), saturate(f.more.w * 1.4 - .5));
    }
    if (hs.y <= -8 && hs.y > -14 && abs(hs.x) < 9 + (hs.y + 8) * 1.2) col = snow > .5 ? day * float3(.9, .94, 1) : float3(.62, .28, .25) * (day * .9 + .08);
    if (h2.y > gy) col = (snow > .5 ? float3(.88, .92, 1.0) : float3(.36, .52, .30)) * day * (hash(h2) > .8 ? .9 : 1);
    col = mix(col, fogc, f.air.w * .62);
    // rain and snow
    if (f.air.y > .02) {
        for (int i = 0; i < 2; i++) {
            float sp = 78 + 34 * i, sl = wind * .5;
            float2 q = float2(c.x + c.y * sl + i * 31, c.y); float lane = floor(q.x / 2);
            float ph = fract((q.y - t * sp) / 34 + hash(float2(lane, i)));
            if (ph > .84 && hash(float2(lane, i + 7)) < .4 + f.air.y * .5 && fract(q.x / 2) < .5) col = mix(col, day * .5 + float3(.42, .52, .62), .5 * f.air.y);
        }
        // drops that sit on the glass and run down
        if (!open) {
        float2 cellD = floor(glass / float2(5, 1)); float lane = cellD.x;
        float run = fract(t * (.05 + .06 * hash(float2(lane, 2))) + hash(float2(lane, 4)));
        float dy = glass.y - run * 70 + 8;
        if (fmod(glass.x, 5) < 1 && dy < 0 && dy > -5 && hash(float2(lane, 8)) < f.air.y) col += .22 * (day + .15);
        if (hash(floor(glass) + 11) > 1 - .045 * f.air.y) col += .18 * (day + .15);
        }
    }
    if (snow > .02) {
        for (int i = 0; i < 3; i++) {
            float sp = 7 + 4 * i; float2 q = c + float2(3 * sin(t * .7 + i + c.y * .06) - t * wind * 26, -t * sp);
            float2 id = floor(q / 7); float2 in = floor(q - id * 7);
            float2 at = floor(float2(hash(id + i), hash(id + 20 + i)) * 7);
            if (hash(id + 40 + i) < snow * .75 && all(abs(in - at) < (i == 2 ? 1.1 : .6))) col = mix(col, day * .55 + .45, .85);
        }
        if (!open && glass.y > 49 + 1.5 * sin(glass.x * .4)) col = day * .9 + .08;      // snow on the sill
    }
    col += f.more.y * float3(.5, .55, .7);
    return col;
}

fragment float4 living_f(V in [[stage_in]], constant Frame &f [[buffer(0)]], constant Quad *q [[buffer(1)]],
                         constant Light *l [[buffer(2)]], constant Box *b [[buffer(3)]],
                         texture2d<float> art [[texture(0)]], texture2d<float> face [[texture(1)]]) {
    constexpr sampler smooth(coord::pixel, filter::linear, address::clamp_to_edge);
    Quad a = q[in.id];
    int kind = int(a.misc.x);
    float2 px = in.px, fw = max(fwidth(px), float2(1e-4)), size = a.rect.zw;
    float t = f.cam.z;

    if (kind <= 2) {                                            // 0 thing or person, 1 floor, 2 wall
        float row = floor(px.y);
        if (a.misc.z != 0) {                                    // sways by whole pixels; > 0 hangs, < 0 stands
            float far = a.misc.z > 0 ? row / size.y : 1 - row / size.y;
            px.x -= round(abs(a.misc.z) * far * sin(t * a.k.w + a.misc.w + far * 1.2));
            if (px.x < 0 || px.x > size.x) discard_fragment();
        }
        float2 cell = clamp(floor(px), float2(0), size - 1), seam = floor(px + .5);
        float2 at = clamp(seam + clamp((px - seam) / fw, -.5, .5), float2(.5), size - .5);
        float4 c = art.sample(smooth, a.uv.xy + at);
        if (c.a < .004) discard_fragment();
        float4 n4 = face.read(uint2(a.uv.xy + cell));
        float3 n = normalize(n4.rgb * 2 - 1);
        if (a.misc.y > 0) n.x = -n.x;
        float2 w = a.rect.xy + (a.misc.y > 0 ? float2(size.x - 1 - cell.x, cell.y) : cell) + .5;
        float3 p = float3(w.x, a.k.z - w.y, a.k.z - f.view.w);
        if (kind == 1) { p = float3(w.x, 0, w.y - f.view.w); n = normalize(float3(n.x, n.z, n.y)); }
        if (kind == 2) p = float3(w.x, f.view.w - w.y, 0);
        float3 light = lit(f, l, b, p, n, w);
        float glow = n4.a > .5 ? a.col.a : 0;
        return float4(min(c.rgb * a.col.rgb * light, c.a) * (1 - glow) + c.rgb * glow, c.a);
    }
    float2 cell = floor(px), w = floor(in.art);
    if (kind == 3) return float4(saturate(outside(f, w, cell)), 1);
    if (kind == 4) {                                            // sunlight hanging in the air
        float s = 0;
        for (int i = 0; i < 18; i++) {
            float d = 6 + i * 8.5, h = f.view.w + d - w.y;
            if (h < 0 || h > 80) continue;
            float3 lo = b[0].lo.xyz, hi = b[0].hi.xyz;           // hidden behind the counter
            if (d < hi.z && w.x > lo.x && w.x < hi.x && h + hi.z - d < hi.y) continue;
            s += through(f, float3(w.x, h, d)) * (1 - d / 175);
        }
        float dust = .65 + .7 * fbm(w * .045 + float2(t * .05, -t * .03));
        s = steps(s / 18 * 2.3 * dust, w, 10);
        return float4(f.sunCol.rgb * s * f.sun.z * .46, 0);
    }
    if (kind == 5) {                                            // glow of a lamp or a flame
        float r = length((cell + .5) / size * 2 - 1);
        return float4(a.col.rgb * steps(pow(saturate(1 - r), 1.8), w, 10) * a.col.a, 0);
    }
    if (kind == 6) {                                            // shadow under something
        float r = length((cell + .5) / size * 2 - 1);
        return float4(0.04, 0.02, 0.09, 1) * (r < 1 ? .42 : 0) * a.col.a;
    }
    if (kind == 7) {                                            // the fire in the stove
        float up = 1 - cell.y / size.y;
        float v = noise(float2(cell.x * .42, cell.y * .34 + t * 4.5)) * .7 + noise(float2(cell.x * .9 + 9, cell.y * .6 + t * 7)) * .4 - up * .85 + .42
                  - abs(cell.x / size.x - .5) * .35;
        float3 c = v > .62 ? float3(1, .95, .62) : v > .44 ? float3(1, .7, .28) : v > .28 ? float3(.91, .33, .22) : v > .16 ? float3(.5, .13, .2) : float3(.18, .08, .16);
        return float4(c, 1);
    }
    if (kind == 8) {                                            // steam
        float r = length((cell + .5) / size * 2 - 1);
        float3 c = saturate(f.amb.rgb * .8 + f.more.w * float3(.35, .25, .18) + .12);
        return r < 1 ? float4(c, 1) * a.col.a : float4(0);
    }
    if (kind == 10) {                                           // outside: rain, snow and fog in front of everything
        float3 day = saturate(f.amb.rgb * 1.15 + f.sky.rgb * .45);
        float4 o = float4(0);
        float d = saturate((w.y - f.scape.y) / 160);              // nearer ground gets less fog
        float fog = f.air.w * (.62 - .3 * d);
        o = float4((day * .62 + .14) * float3(.96, .99, 1.05) * fog, fog);
        float wind = f.more.x;
        if (f.air.y > .02) {
            for (int i = 0; i < 3; i++) {
                float sp = 120 + 50 * i, sl = wind * .5 + .12;
                float2 q = float2(w.x + w.y * sl + i * 31, w.y); float lane = floor(q.x / 3);
                float ph = fract((q.y - t * sp) / (40 + 10 * i) + hash(float2(lane, i)));
                if (ph > .86 && hash(float2(lane, i + 7)) < .3 + f.air.y * .5 && fract(q.x / 3) < .34) {
                    float a = .45 * f.air.y; o = o * (1 - a) + float4((day * .5 + float3(.42, .52, .62)) * a, a);
                }
            }
        }
        if (f.air.z > .02) {
            for (int i = 0; i < 3; i++) {
                float sp = 9 + 6 * i; float2 q = w + float2(3 * sin(t * .7 + i + w.y * .05) - t * wind * 30, -t * sp);
                float2 id = floor(q / 11); float2 in2 = floor(q - id * 11) - floor(float2(hash(id + i), hash(id + 20 + i)) * 10);
                if (hash(id + 40 + i) < f.air.z * .4 && all(in2 >= 0) && all(in2 < (i == 2 ? 2.0 : 1.0))) { float a = .85; o = o * (1 - a) + float4((day * .55 + .45) * a, a); }
            }
        }
        o.rgb += f.more.y * float3(.25, .28, .36) * .6;
        return o;
    }
    // 9: a speck of dust, seen only where the sun crosses the air
    float s = through(f, a.uv.xyz) * f.sun.z * shaded(f, b, a.uv.xyz);
    return float4(f.sunCol.rgb * s * a.col.a, 0);
}
