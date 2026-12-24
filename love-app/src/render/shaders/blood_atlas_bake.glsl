#ifdef PIXEL
// Procedural GPU baker for a 512x256 RGBA8 blood puddle atlas (4x2 = 8 distinct 128x128 variants).
// Raw non-premultiplied channel packing (bake with blend mode "replace", "premultiplied"):
//   R = liquid thickness mask (0 outside, 0.02..0.18 thin meniscus, 0.18..1.0 deep pool)
//   G = capillary ground-soak halo derived from main pool field
//   B = liquid dome normal X * 0.5 + 0.5
//   A = liquid dome normal Y * 0.5 + 0.5

LOVE_HIGHP_OR_MEDIUMP number hash21(LOVE_HIGHP_OR_MEDIUMP vec2 p, LOVE_HIGHP_OR_MEDIUMP number seed)
{
    LOVE_HIGHP_OR_MEDIUMP vec3 p3 = fract(vec3(p.xyx) * 0.1031 + seed * 0.0173);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

LOVE_HIGHP_OR_MEDIUMP number hash11(LOVE_HIGHP_OR_MEDIUMP number n, LOVE_HIGHP_OR_MEDIUMP number seed)
{
    return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453123);
}

LOVE_HIGHP_OR_MEDIUMP number valueNoise(LOVE_HIGHP_OR_MEDIUMP vec2 p, LOVE_HIGHP_OR_MEDIUMP number scale, LOVE_HIGHP_OR_MEDIUMP number seed)
{
    LOVE_HIGHP_OR_MEDIUMP vec2 x = p * scale;
    LOVE_HIGHP_OR_MEDIUMP vec2 g = floor(x);
    LOVE_HIGHP_OR_MEDIUMP vec2 f = x - g;
    f = f * f * (3.0 - 2.0 * f);

    LOVE_HIGHP_OR_MEDIUMP number a = hash21(g, seed);
    LOVE_HIGHP_OR_MEDIUMP number b = hash21(g + vec2(1.0, 0.0), seed);
    LOVE_HIGHP_OR_MEDIUMP number c = hash21(g + vec2(0.0, 1.0), seed);
    LOVE_HIGHP_OR_MEDIUMP number d = hash21(g + vec2(1.0, 1.0), seed);

    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

LOVE_HIGHP_OR_MEDIUMP number segDist(LOVE_HIGHP_OR_MEDIUMP vec2 p, LOVE_HIGHP_OR_MEDIUMP vec2 a, LOVE_HIGHP_OR_MEDIUMP vec2 b)
{
    LOVE_HIGHP_OR_MEDIUMP vec2 pa = p - a;
    LOVE_HIGHP_OR_MEDIUMP vec2 ba = b - a;
    LOVE_HIGHP_OR_MEDIUMP number h = clamp(dot(pa, ba) / max(0.00001, dot(ba, ba)), 0.0, 1.0);
    return length(pa - ba * h);
}

// Returns vec2(fullFluidField, mainPoolField)
LOVE_HIGHP_OR_MEDIUMP vec2 evalFluidField(LOVE_HIGHP_OR_MEDIUMP vec2 pos, LOVE_HIGHP_OR_MEDIUMP number variant, LOVE_HIGHP_OR_MEDIUMP number seed)
{
    // 2-octave organic domain warping so edges follow uneven soil
    LOVE_HIGHP_OR_MEDIUMP vec2 w1 = vec2(
        valueNoise(pos + vec2(3.7, 1.3), 3.0, seed + 1.1) - 0.5,
        valueNoise(pos + vec2(8.1, 5.9), 3.0, seed + 4.7) - 0.5
    ) * 0.15;
    LOVE_HIGHP_OR_MEDIUMP vec2 w2 = vec2(
        valueNoise(pos + vec2(2.4, 9.2), 7.5, seed + 7.3) - 0.5,
        valueNoise(pos + vec2(6.5, 4.1), 7.5, seed + 11.9) - 0.5
    ) * 0.045;
    LOVE_HIGHP_OR_MEDIUMP vec2 q = pos + w1 + w2;

    // Slight forward stretch variety on some variants for directional impact pooling
    LOVE_HIGHP_OR_MEDIUMP number stretchX = 1.0 + (hash11(variant, 2.3) - 0.35) * 0.28;
    LOVE_HIGHP_OR_MEDIUMP vec2 coreD = (q - vec2(-0.08, (hash11(variant, 5.1) - 0.5) * 0.08)) / vec2(0.28 * stretchX, 0.25);
    LOVE_HIGHP_OR_MEDIUMP number mainField = 0.72 * exp(-dot(coreD, coreD));

    // 5 deterministic asymmetrical fused lobes forming natural concave necks
    for (int i = 0; i < 5; i++) {
        LOVE_HIGHP_OR_MEDIUMP number fi = float(i);
        LOVE_HIGHP_OR_MEDIUMP number ang = fi * 1.256637 + hash11(fi * 3.1 + variant, 9.7) * 1.1;
        LOVE_HIGHP_OR_MEDIUMP number dist = 0.16 + hash11(fi * 5.7 + variant, 13.3) * 0.19;
        // Variant 2, 5, 7 encourage a narrowly bridged secondary sub-pool forward along +X
        if (i == 4 && (variant > 1.5 && variant < 2.5 || variant > 4.5 && variant < 5.5 || variant > 6.5)) {
            ang = (hash11(variant, 17.9) - 0.5) * 1.2;
            dist = 0.38 + hash11(variant, 19.3) * 0.09;
        }
        LOVE_HIGHP_OR_MEDIUMP vec2 lPos = vec2(-0.06, 0.0) + vec2(cos(ang), sin(ang)) * dist;
        LOVE_HIGHP_OR_MEDIUMP number rx = 0.14 + hash11(fi * 7.3 + variant, 23.1) * 0.11;
        LOVE_HIGHP_OR_MEDIUMP number ry = 0.12 + hash11(fi * 11.1 + variant, 29.7) * 0.10;
        LOVE_HIGHP_OR_MEDIUMP number lRot = hash11(fi * 2.9 + variant, 31.3) * 6.2831853;
        LOVE_HIGHP_OR_MEDIUMP number cs = cos(lRot);
        LOVE_HIGHP_OR_MEDIUMP number sn = sin(lRot);
        LOVE_HIGHP_OR_MEDIUMP vec2 d = q - lPos;
        LOVE_HIGHP_OR_MEDIUMP vec2 rd = vec2(d.x * cs + d.y * sn, -d.x * sn + d.y * cs) / vec2(rx, ry);
        LOVE_HIGHP_OR_MEDIUMP number amp = 0.44 + hash11(fi * 4.3 + variant, 37.9) * 0.24;
        mainField += amp * exp(-dot(rd, rd));
    }

    // 3 thin tapered splash tendrils extending mainly into +X impact hemisphere
    LOVE_HIGHP_OR_MEDIUMP number tendrilField = 0.0;
    for (int i = 0; i < 3; i++) {
        LOVE_HIGHP_OR_MEDIUMP number fi = float(i);
        LOVE_HIGHP_OR_MEDIUMP number tAng = (fi - 1.0) * 0.72 + (hash11(fi * 6.1 + variant, 41.3) - 0.5) * 0.52;
        LOVE_HIGHP_OR_MEDIUMP vec2 dir = vec2(cos(tAng), sin(tAng));
        LOVE_HIGHP_OR_MEDIUMP vec2 a = dir * (0.14 + hash11(fi + variant, 43.1) * 0.07);
        LOVE_HIGHP_OR_MEDIUMP vec2 b = dir * (0.42 + hash11(fi + variant, 47.7) * 0.22);
        LOVE_HIGHP_OR_MEDIUMP number td = segDist(q, a, b);
        LOVE_HIGHP_OR_MEDIUMP number proj = clamp(dot(q - a, b - a) / max(0.0001, dot(b - a, b - a)), 0.0, 1.0);
        LOVE_HIGHP_OR_MEDIUMP number width = mix(0.075, 0.024, proj);
        tendrilField += (0.50 * (1.0 - proj * 0.30)) * exp(-(td * td) / max(0.0002, width * width));
    }

    LOVE_HIGHP_OR_MEDIUMP number poolCombined = mainField + tendrilField * 0.72;

    // 11 satellite splatter droplets: 8 forward +X cone, 3 rear/side spatter
    // Stretched 1.4x..2.1x along radial flight ray (teardrop blood-spatter physics)
    LOVE_HIGHP_OR_MEDIUMP number dropField = 0.0;
    for (int i = 0; i < 11; i++) {
        LOVE_HIGHP_OR_MEDIUMP number fi = float(i);
        LOVE_HIGHP_OR_MEDIUMP number dAng;
        LOVE_HIGHP_OR_MEDIUMP number dRad;
        LOVE_HIGHP_OR_MEDIUMP number dSize;
        if (i < 8) {
            dAng = -1.05 + (2.10 * hash11(fi * 8.3 + variant, 53.1));
            dRad = 0.36 + hash11(fi * 9.7 + variant, 59.3) * 0.46;
            dSize = 0.028 + hash11(fi * 13.1 + variant, 61.7) * 0.036;
        } else {
            dAng = 1.65 + hash11(fi * 11.9 + variant, 67.3) * 3.0;
            dRad = 0.34 + hash11(fi * 7.1 + variant, 71.9) * 0.32;
            dSize = 0.022 + hash11(fi * 15.7 + variant, 73.3) * 0.024;
        }
        LOVE_HIGHP_OR_MEDIUMP vec2 dir = vec2(cos(dAng), sin(dAng));
        LOVE_HIGHP_OR_MEDIUMP vec2 perp = vec2(-dir.y, dir.x);
        LOVE_HIGHP_OR_MEDIUMP vec2 dCenter = dir * dRad + vec2(-0.04, 0.0);
        // Slightly less noise warp on droplets so teardrops read crisp
        LOVE_HIGHP_OR_MEDIUMP vec2 dp = (pos + w2 * 0.45) - dCenter;
        LOVE_HIGHP_OR_MEDIUMP number elong = 1.40 + hash11(fi * 4.9 + variant, 79.1) * 0.70;
        LOVE_HIGHP_OR_MEDIUMP number along = dot(dp, dir) / (dSize * elong);
        LOVE_HIGHP_OR_MEDIUMP number across = dot(dp, perp) / dSize;
        // Subtle teardrop pinch toward the pool center
        LOVE_HIGHP_OR_MEDIUMP number pinch = mix(0.82, 1.18, clamp(along * 0.5 + 0.5, 0.0, 1.0));
        LOVE_HIGHP_OR_MEDIUMP number dVal = 0.88 * exp(-(along * along + (across * pinch) * (across * pinch)));
        dropField = max(dropField, dVal);
    }

    // Subtle porous edge micro-grain
    LOVE_HIGHP_OR_MEDIUMP number grain = (valueNoise(pos, 18.0, seed + 23.7) - 0.5) * 0.055;
    LOVE_HIGHP_OR_MEDIUMP number fullF = max(poolCombined, dropField) + grain;
    LOVE_HIGHP_OR_MEDIUMP number soakM = mainField + tendrilField * 0.35 + grain * 0.5;
    return vec2(fullF, soakM);
}

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords)
{
    LOVE_HIGHP_OR_MEDIUMP vec2 uv = texture_coords;
    LOVE_HIGHP_OR_MEDIUMP vec2 grid = uv * vec2(4.0, 2.0);
    LOVE_HIGHP_OR_MEDIUMP vec2 cell = floor(grid);
    LOVE_HIGHP_OR_MEDIUMP number variant = cell.y * 4.0 + cell.x;
    LOVE_HIGHP_OR_MEDIUMP number seed = variant * 31.7 + 7.3;

    LOVE_HIGHP_OR_MEDIUMP vec2 p = fract(grid) * 2.0 - 1.0;
    LOVE_HIGHP_OR_MEDIUMP number edge = max(abs(p.x), abs(p.y));
    LOVE_HIGHP_OR_MEDIUMP number borderMask = smoothstep(0.95, 0.86, edge);

    LOVE_HIGHP_OR_MEDIUMP vec2 fm = evalFluidField(p, variant, seed);
    LOVE_HIGHP_OR_MEDIUMP number F = fm.x * borderMask;
    LOVE_HIGHP_OR_MEDIUMP number M = fm.y * borderMask;

    // R: thickness mask (0 outside, crisp anti-aliased meniscus edge, rounded interior depth)
    LOVE_HIGHP_OR_MEDIUMP number mask = smoothstep(0.39, 0.45, F);
    LOVE_HIGHP_OR_MEDIUMP number rawDepth = clamp((F - 0.42) / 0.90, 0.0, 1.0);
    LOVE_HIGHP_OR_MEDIUMP number thickness = mask * (0.18 + 0.82 * pow(rawDepth, 0.65));

    // G: capillary ground-soak halo derived from main pool field (not tiny droplets)
    LOVE_HIGHP_OR_MEDIUMP number soak = smoothstep(0.14, 0.44, M) * borderMask;

    // B, A: finite-difference 2D gradient of domed liquid height, soft-saturated
    LOVE_HIGHP_OR_MEDIUMP number eps = 0.016;
    LOVE_HIGHP_OR_MEDIUMP number fxp = evalFluidField(p + vec2(eps, 0.0), variant, seed).x * borderMask;
    LOVE_HIGHP_OR_MEDIUMP number fxn = evalFluidField(p - vec2(eps, 0.0), variant, seed).x * borderMask;
    LOVE_HIGHP_OR_MEDIUMP number fyp = evalFluidField(p + vec2(0.0, eps), variant, seed).x * borderMask;
    LOVE_HIGHP_OR_MEDIUMP number fyn = evalFluidField(p - vec2(0.0, eps), variant, seed).x * borderMask;

    LOVE_HIGHP_OR_MEDIUMP number hxp = pow(clamp((fxp - 0.39) / 0.90, 0.0, 1.0), 0.42);
    LOVE_HIGHP_OR_MEDIUMP number hxn = pow(clamp((fxn - 0.39) / 0.90, 0.0, 1.0), 0.42);
    LOVE_HIGHP_OR_MEDIUMP number hyp = pow(clamp((fyp - 0.39) / 0.90, 0.0, 1.0), 0.42);
    LOVE_HIGHP_OR_MEDIUMP number hyn = pow(clamp((fyn - 0.39) / 0.90, 0.0, 1.0), 0.42);

    // Gradient points downhill in XY (surface normal XY = -dh/dpos)
    LOVE_HIGHP_OR_MEDIUMP vec2 grad = -vec2(hxp - hxn, hyp - hyn) / (2.0 * eps);
    LOVE_HIGHP_OR_MEDIUMP vec2 normXY = (grad / (1.0 + length(grad))) * smoothstep(0.36, 0.46, F);

    return vec4(
        clamp(thickness, 0.0, 1.0),
        clamp(soak, 0.0, 1.0),
        clamp(normXY.x * 0.5 + 0.5, 0.0, 1.0),
        clamp(normXY.y * 0.5 + 0.5, 0.0, 1.0)
    );
}
#endif
