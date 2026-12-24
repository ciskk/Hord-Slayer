#ifdef PIXEL
// Procedural GPU baker for a 512x512 RGBA8 fluid puddle atlas (4x4 = 16 distinct 128x128 variants).
// 4 distinct physical archetypes (rows 0..3):
//   Row 0 (0..3)   = Coalesced Deep Pool (heavy asymmetric pool + fused lobes + short fingers + tight perimeter drops)
//   Row 1 (4..7)   = High-Velocity Directional Spray (shifted core + 4 sweeping streaks + 15 elongated teardrop flecks)
//   Row 2 (8..11)  = Fractured Multi-Pool Cluster (3 scattered sub-pools + 10 dispersed droplets)
//   Row 3 (12..15) = Heavy Viscous Clot / Smear (compact craggy body + smeared tail + 4 sparse flecks)
// Raw non-premultiplied channel packing (bake with blend mode "replace", "premultiplied"):
//   R = liquid thickness mask (0 outside, 0.02..0.18 thin meniscus, 0.18..1.0 deep pool)
//   G = capillary ground-soak halo derived from main pool bodies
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

LOVE_HIGHP_OR_MEDIUMP number evalDrop(
    LOVE_HIGHP_OR_MEDIUMP vec2 pos,
    LOVE_HIGHP_OR_MEDIUMP vec2 warpSmall,
    LOVE_HIGHP_OR_MEDIUMP vec2 center,
    LOVE_HIGHP_OR_MEDIUMP number ang,
    LOVE_HIGHP_OR_MEDIUMP number dSize,
    LOVE_HIGHP_OR_MEDIUMP number elong
) {
    LOVE_HIGHP_OR_MEDIUMP vec2 dir = vec2(cos(ang), sin(ang));
    LOVE_HIGHP_OR_MEDIUMP vec2 perp = vec2(-dir.y, dir.x);
    LOVE_HIGHP_OR_MEDIUMP vec2 dp = (pos + warpSmall) - center;
    LOVE_HIGHP_OR_MEDIUMP number along = dot(dp, dir) / (dSize * elong);
    LOVE_HIGHP_OR_MEDIUMP number across = dot(dp, perp) / dSize;
    LOVE_HIGHP_OR_MEDIUMP number pinch = mix(0.80, 1.20, clamp(along * 0.5 + 0.5, 0.0, 1.0));
    return 0.88 * exp(-(along * along + (across * pinch) * (across * pinch)));
}

// Returns vec2(fullFluidField, mainPoolField)
LOVE_HIGHP_OR_MEDIUMP vec2 evalFluidField(
    LOVE_HIGHP_OR_MEDIUMP vec2 pos,
    LOVE_HIGHP_OR_MEDIUMP number variant,
    LOVE_HIGHP_OR_MEDIUMP number arch,
    LOVE_HIGHP_OR_MEDIUMP number seed
) {
    LOVE_HIGHP_OR_MEDIUMP number wAmp1 = (arch > 2.5) ? 0.22 : ((arch > 1.5) ? 0.16 : 0.14);
    LOVE_HIGHP_OR_MEDIUMP number wAmp2 = (arch > 2.5) ? 0.068 : 0.046;

    LOVE_HIGHP_OR_MEDIUMP vec2 w1 = vec2(
        valueNoise(pos + vec2(3.7, 1.3), 3.0, seed + 1.1) - 0.5,
        valueNoise(pos + vec2(8.1, 5.9), 3.0, seed + 4.7) - 0.5
    ) * wAmp1;
    LOVE_HIGHP_OR_MEDIUMP vec2 w2 = vec2(
        valueNoise(pos + vec2(2.4, 9.2), 7.8, seed + 7.3) - 0.5,
        valueNoise(pos + vec2(6.5, 4.1), 7.8, seed + 11.9) - 0.5
    ) * wAmp2;
    LOVE_HIGHP_OR_MEDIUMP vec2 q = pos + w1 + w2;
    LOVE_HIGHP_OR_MEDIUMP vec2 wSmall = w2 * 0.42;

    LOVE_HIGHP_OR_MEDIUMP number mainField = 0.0;
    LOVE_HIGHP_OR_MEDIUMP number streakField = 0.0;
    LOVE_HIGHP_OR_MEDIUMP number dropField = 0.0;

    if (arch < 0.5) {
        // Archetype 0: Coalesced Deep Pool
        LOVE_HIGHP_OR_MEDIUMP number stretchX = 1.0 + (hash11(variant, 2.3) - 0.35) * 0.32;
        LOVE_HIGHP_OR_MEDIUMP vec2 coreD = (q - vec2(-0.04, (hash11(variant, 5.1) - 0.5) * 0.08)) / vec2(0.31 * stretchX, 0.28);
        mainField = 0.78 * exp(-dot(coreD, coreD));

        for (int i = 0; i < 5; i++) {
            LOVE_HIGHP_OR_MEDIUMP number fi = float(i);
            LOVE_HIGHP_OR_MEDIUMP number ang = fi * 1.256637 + hash11(fi * 3.1 + variant, 9.7) * 1.15;
            LOVE_HIGHP_OR_MEDIUMP number dist = 0.16 + hash11(fi * 5.7 + variant, 13.3) * 0.20;
            if (i == 4 && (variant > 1.5)) {
                ang = (hash11(variant, 17.9) - 0.5) * 1.4;
                dist = 0.36 + hash11(variant, 19.3) * 0.10;
            }
            LOVE_HIGHP_OR_MEDIUMP vec2 lPos = vec2(-0.03, 0.0) + vec2(cos(ang), sin(ang)) * dist;
            LOVE_HIGHP_OR_MEDIUMP number rx = 0.15 + hash11(fi * 7.3 + variant, 23.1) * 0.12;
            LOVE_HIGHP_OR_MEDIUMP number ry = 0.13 + hash11(fi * 11.1 + variant, 29.7) * 0.10;
            LOVE_HIGHP_OR_MEDIUMP number lRot = hash11(fi * 2.9 + variant, 31.3) * 6.2831853;
            LOVE_HIGHP_OR_MEDIUMP number cs = cos(lRot);
            LOVE_HIGHP_OR_MEDIUMP number sn = sin(lRot);
            LOVE_HIGHP_OR_MEDIUMP vec2 d = q - lPos;
            LOVE_HIGHP_OR_MEDIUMP vec2 rd = vec2(d.x * cs + d.y * sn, -d.x * sn + d.y * cs) / vec2(rx, ry);
            mainField += (0.46 + hash11(fi * 4.3 + variant, 37.9) * 0.24) * exp(-dot(rd, rd));
        }

        // 2 short capillary fingers
        for (int i = 0; i < 2; i++) {
            LOVE_HIGHP_OR_MEDIUMP number fi = float(i);
            LOVE_HIGHP_OR_MEDIUMP number tAng = hash11(fi * 7.7 + variant, 41.3) * 6.2831853;
            LOVE_HIGHP_OR_MEDIUMP vec2 dir = vec2(cos(tAng), sin(tAng));
            LOVE_HIGHP_OR_MEDIUMP vec2 a = dir * 0.20;
            LOVE_HIGHP_OR_MEDIUMP vec2 b = dir * (0.46 + hash11(fi + variant, 47.7) * 0.15);
            LOVE_HIGHP_OR_MEDIUMP number td = segDist(q, a, b);
            LOVE_HIGHP_OR_MEDIUMP number proj = clamp(dot(q - a, b - a) / max(0.0001, dot(b - a, b - a)), 0.0, 1.0);
            LOVE_HIGHP_OR_MEDIUMP number width = mix(0.072, 0.025, proj);
            streakField += (0.46 * (1.0 - proj * 0.25)) * exp(-(td * td) / max(0.0002, width * width));
        }

        // 6 tight perimeter droplets
        for (int i = 0; i < 6; i++) {
            LOVE_HIGHP_OR_MEDIUMP number fi = float(i);
            LOVE_HIGHP_OR_MEDIUMP number dAng = fi * 1.0472 + hash11(fi * 8.3 + variant, 53.1) * 0.9;
            LOVE_HIGHP_OR_MEDIUMP number dRad = 0.44 + hash11(fi * 9.7 + variant, 59.3) * 0.26;
            LOVE_HIGHP_OR_MEDIUMP number dSize = 0.026 + hash11(fi * 13.1 + variant, 61.7) * 0.030;
            LOVE_HIGHP_OR_MEDIUMP vec2 ctr = vec2(cos(dAng), sin(dAng)) * dRad;
            dropField = max(dropField, evalDrop(pos, wSmall, ctr, dAng, dSize, 1.35 + hash11(fi + variant, 79.1) * 0.45));
        }
    } else if (arch < 1.5) {
        // Archetype 1: High-Velocity Directional Spray (+X cone)
        LOVE_HIGHP_OR_MEDIUMP vec2 origin = vec2(-0.22, (hash11(variant, 5.9) - 0.5) * 0.10);
        LOVE_HIGHP_OR_MEDIUMP vec2 coreD = (q - origin) / vec2(0.24, 0.20);
        mainField = 0.72 * exp(-dot(coreD, coreD));

        for (int i = 0; i < 3; i++) {
            LOVE_HIGHP_OR_MEDIUMP number fi = float(i);
            LOVE_HIGHP_OR_MEDIUMP number ang = (fi - 1.0) * 1.3 + (hash11(fi * 3.1 + variant, 9.7) - 0.5) * 0.8;
            LOVE_HIGHP_OR_MEDIUMP number dist = 0.14 + hash11(fi * 5.7 + variant, 13.3) * 0.14;
            LOVE_HIGHP_OR_MEDIUMP vec2 lPos = origin + vec2(cos(ang), sin(ang)) * dist;
            LOVE_HIGHP_OR_MEDIUMP vec2 d = (q - lPos) / vec2(0.16, 0.12);
            mainField += 0.44 * exp(-dot(d, d));
        }

        // 4 long narrow sweeping splash streaks fanning toward +X
        for (int i = 0; i < 4; i++) {
            LOVE_HIGHP_OR_MEDIUMP number fi = float(i);
            LOVE_HIGHP_OR_MEDIUMP number tAng = (fi - 1.5) * 0.44 + (hash11(fi * 6.1 + variant, 41.3) - 0.5) * 0.34;
            LOVE_HIGHP_OR_MEDIUMP vec2 dir = vec2(cos(tAng), sin(tAng));
            LOVE_HIGHP_OR_MEDIUMP vec2 a = origin + dir * (0.10 + hash11(fi + variant, 43.1) * 0.08);
            LOVE_HIGHP_OR_MEDIUMP vec2 b = origin + dir * (0.56 + hash11(fi + variant, 47.7) * 0.34);
            LOVE_HIGHP_OR_MEDIUMP number td = segDist(q, a, b);
            LOVE_HIGHP_OR_MEDIUMP number proj = clamp(dot(q - a, b - a) / max(0.0001, dot(b - a, b - a)), 0.0, 1.0);
            LOVE_HIGHP_OR_MEDIUMP number width = mix(0.068, 0.018, proj);
            streakField += (0.54 * (1.0 - proj * 0.28)) * exp(-(td * td) / max(0.0002, width * width));
        }

        // 15 elongated teardrop satellite droplets & fine mist flecks
        for (int i = 0; i < 15; i++) {
            LOVE_HIGHP_OR_MEDIUMP number fi = float(i);
            LOVE_HIGHP_OR_MEDIUMP number dAng;
            LOVE_HIGHP_OR_MEDIUMP number dRad;
            LOVE_HIGHP_OR_MEDIUMP number dSize;
            LOVE_HIGHP_OR_MEDIUMP number elong;
            if (i < 12) {
                dAng = -1.08 + 2.16 * hash11(fi * 8.3 + variant, 53.1);
                dRad = 0.30 + hash11(fi * 9.7 + variant, 59.3) * 0.72;
                dSize = (i < 7) ? (0.024 + hash11(fi * 13.1 + variant, 61.7) * 0.028) : (0.015 + hash11(fi * 11.3 + variant, 63.1) * 0.016);
                elong = 1.65 + hash11(fi * 4.9 + variant, 79.1) * 0.90;
            } else {
                dAng = 1.9 + hash11(fi * 11.9 + variant, 67.3) * 2.5;
                dRad = 0.26 + hash11(fi * 7.1 + variant, 71.9) * 0.26;
                dSize = 0.018 + hash11(fi * 15.7 + variant, 73.3) * 0.018;
                elong = 1.35 + hash11(fi * 3.7 + variant, 83.1) * 0.45;
            }
            LOVE_HIGHP_OR_MEDIUMP vec2 ctr = origin + vec2(cos(dAng), sin(dAng)) * dRad;
            dropField = max(dropField, evalDrop(pos, wSmall, ctr, dAng, dSize, elong));
        }
    } else if (arch < 2.5) {
        // Archetype 2: Fractured Multi-Pool Cluster (3 scattered sub-pools + 10 dispersed droplets)
        for (int i = 0; i < 3; i++) {
            LOVE_HIGHP_OR_MEDIUMP number fi = float(i);
            LOVE_HIGHP_OR_MEDIUMP number pAng = fi * 2.0944 + hash11(fi * 4.7 + variant, 12.1) * 1.1;
            LOVE_HIGHP_OR_MEDIUMP number pDist = (i == 0) ? (0.12 + hash11(variant, 14.3) * 0.14) : (0.34 + hash11(fi * 6.3 + variant, 18.7) * 0.20);
            LOVE_HIGHP_OR_MEDIUMP vec2 pCtr = vec2(cos(pAng), sin(pAng)) * pDist;
            LOVE_HIGHP_OR_MEDIUMP number prx = (i == 0) ? (0.22 + hash11(variant, 21.1) * 0.06) : (0.14 + hash11(fi + variant, 23.7) * 0.08);
            LOVE_HIGHP_OR_MEDIUMP number pry = prx * (0.68 + hash11(fi * 3.9 + variant, 27.3) * 0.45);
            LOVE_HIGHP_OR_MEDIUMP number pRot = hash11(fi * 5.3 + variant, 33.1) * 6.2831853;
            LOVE_HIGHP_OR_MEDIUMP number cs = cos(pRot);
            LOVE_HIGHP_OR_MEDIUMP number sn = sin(pRot);
            LOVE_HIGHP_OR_MEDIUMP vec2 d = q - pCtr;
            LOVE_HIGHP_OR_MEDIUMP vec2 rd = vec2(d.x * cs + d.y * sn, -d.x * sn + d.y * cs) / vec2(prx, pry);
            mainField += (i == 0 ? 0.80 : 0.66) * exp(-dot(rd, rd));

            // Small lobe attached to each sub-pool for organic irregularity
            LOVE_HIGHP_OR_MEDIUMP number sAng = pRot + 1.8 + hash11(fi * 7.1 + variant, 39.3);
            LOVE_HIGHP_OR_MEDIUMP vec2 sCtr = pCtr + vec2(cos(sAng), sin(sAng)) * (prx * 0.72);
            LOVE_HIGHP_OR_MEDIUMP vec2 sd = (q - sCtr) / vec2(prx * 0.62, pry * 0.56);
            mainField += 0.44 * exp(-dot(sd, sd));
        }

        // Occasional delicate bridge between sub-pool 0 and 1 on even variants
        if (mod(variant, 2.0) < 0.5) {
            LOVE_HIGHP_OR_MEDIUMP number bAng = hash11(variant, 44.3) * 6.2831853;
            LOVE_HIGHP_OR_MEDIUMP vec2 ba = vec2(cos(bAng), sin(bAng)) * 0.05;
            LOVE_HIGHP_OR_MEDIUMP vec2 bb = vec2(cos(bAng + 0.6), sin(bAng + 0.6)) * 0.36;
            LOVE_HIGHP_OR_MEDIUMP number td = segDist(q, ba, bb);
            streakField += 0.40 * exp(-(td * td) / 0.0014);
        }

        // 10 scattered droplets & flecks between sub-pools
        for (int i = 0; i < 10; i++) {
            LOVE_HIGHP_OR_MEDIUMP number fi = float(i);
            LOVE_HIGHP_OR_MEDIUMP number dAng = hash11(fi * 9.1 + variant, 55.7) * 6.2831853;
            LOVE_HIGHP_OR_MEDIUMP number dRad = 0.24 + hash11(fi * 6.7 + variant, 61.9) * 0.52;
            LOVE_HIGHP_OR_MEDIUMP number dSize = 0.018 + hash11(fi * 11.7 + variant, 67.1) * 0.028;
            LOVE_HIGHP_OR_MEDIUMP vec2 ctr = vec2(cos(dAng), sin(dAng)) * dRad;
            dropField = max(dropField, evalDrop(pos, wSmall, ctr, dAng, dSize, 1.15 + hash11(fi + variant, 75.3) * 0.70));
        }
    } else {
        // Archetype 3: Heavy Viscous Clot / Smear
        LOVE_HIGHP_OR_MEDIUMP number smearAng = (hash11(variant, 4.9) - 0.5) * 0.65;
        LOVE_HIGHP_OR_MEDIUMP vec2 sDir = vec2(cos(smearAng), sin(smearAng));
        LOVE_HIGHP_OR_MEDIUMP vec2 sPerp = vec2(-sDir.y, sDir.x);

        LOVE_HIGHP_OR_MEDIUMP vec2 d0 = q - vec2(-0.10, 0.0);
        LOVE_HIGHP_OR_MEDIUMP vec2 rd0 = vec2(dot(d0, sDir) / 0.34, dot(d0, sPerp) / 0.22);
        mainField = 0.86 * exp(-dot(rd0, rd0));

        // 3 heavy clotted bulges
        for (int i = 0; i < 3; i++) {
            LOVE_HIGHP_OR_MEDIUMP number fi = float(i);
            LOVE_HIGHP_OR_MEDIUMP number ang = fi * 2.1 + hash11(fi * 3.7 + variant, 11.7) * 1.1;
            LOVE_HIGHP_OR_MEDIUMP vec2 lPos = vec2(-0.08, 0.0) + vec2(cos(ang), sin(ang)) * (0.14 + hash11(fi + variant, 15.1) * 0.14);
            LOVE_HIGHP_OR_MEDIUMP vec2 ld = (q - lPos) / vec2(0.18 + hash11(fi + variant, 19.9) * 0.08, 0.15 + hash11(fi + variant, 23.3) * 0.07);
            mainField += 0.50 * exp(-dot(ld, ld));
        }

        // 1 heavy smeared tail along +X
        LOVE_HIGHP_OR_MEDIUMP vec2 ta = vec2(-0.04, 0.0);
        LOVE_HIGHP_OR_MEDIUMP vec2 tb = ta + sDir * (0.50 + hash11(variant, 45.7) * 0.18);
        LOVE_HIGHP_OR_MEDIUMP number td = segDist(q, ta, tb);
        LOVE_HIGHP_OR_MEDIUMP number proj = clamp(dot(q - ta, tb - ta) / max(0.0001, dot(tb - ta, tb - ta)), 0.0, 1.0);
        LOVE_HIGHP_OR_MEDIUMP number width = mix(0.15, 0.055, proj);
        streakField += (0.58 * (1.0 - proj * 0.22)) * exp(-(td * td) / max(0.0004, width * width));

        // 4 sparse tiny flecks
        for (int i = 0; i < 4; i++) {
            LOVE_HIGHP_OR_MEDIUMP number fi = float(i);
            LOVE_HIGHP_OR_MEDIUMP number dAng = hash11(fi * 10.3 + variant, 57.1) * 6.2831853;
            LOVE_HIGHP_OR_MEDIUMP number dRad = 0.42 + hash11(fi * 8.1 + variant, 63.7) * 0.28;
            LOVE_HIGHP_OR_MEDIUMP number dSize = 0.017 + hash11(fi * 12.9 + variant, 69.3) * 0.018;
            LOVE_HIGHP_OR_MEDIUMP vec2 ctr = vec2(cos(dAng), sin(dAng)) * dRad;
            dropField = max(dropField, evalDrop(pos, wSmall, ctr, dAng, dSize, 1.25 + hash11(fi + variant, 77.9) * 0.45));
        }
    }

    LOVE_HIGHP_OR_MEDIUMP number poolCombined = mainField + streakField * 0.72;
    LOVE_HIGHP_OR_MEDIUMP number grain = (valueNoise(pos, 18.0, seed + 23.7) - 0.5) * 0.052;
    LOVE_HIGHP_OR_MEDIUMP number fullF = max(poolCombined, dropField) + grain;
    LOVE_HIGHP_OR_MEDIUMP number soakM = mainField + streakField * 0.34 + grain * 0.5;
    return vec2(fullF, soakM);
}

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords)
{
    LOVE_HIGHP_OR_MEDIUMP vec2 uv = texture_coords;
    LOVE_HIGHP_OR_MEDIUMP vec2 grid = uv * vec2(4.0, 4.0);
    LOVE_HIGHP_OR_MEDIUMP vec2 cell = floor(grid);
    LOVE_HIGHP_OR_MEDIUMP number variant = cell.y * 4.0 + cell.x;
    LOVE_HIGHP_OR_MEDIUMP number arch = floor(variant / 4.0);
    LOVE_HIGHP_OR_MEDIUMP number seed = variant * 31.7 + 7.3;

    LOVE_HIGHP_OR_MEDIUMP vec2 p = fract(grid) * 2.0 - 1.0;
    LOVE_HIGHP_OR_MEDIUMP number edge = max(abs(p.x), abs(p.y));
    LOVE_HIGHP_OR_MEDIUMP number borderMask = smoothstep(0.95, 0.85, edge);

    LOVE_HIGHP_OR_MEDIUMP vec2 fm = evalFluidField(p, variant, arch, seed);
    LOVE_HIGHP_OR_MEDIUMP number F = fm.x * borderMask;
    LOVE_HIGHP_OR_MEDIUMP number M = fm.y * borderMask;

    // R: thickness mask (0 outside, crisp anti-aliased meniscus edge, rounded interior depth)
    LOVE_HIGHP_OR_MEDIUMP number mask = smoothstep(0.39, 0.45, F);
    LOVE_HIGHP_OR_MEDIUMP number rawDepth = clamp((F - 0.42) / 0.90, 0.0, 1.0);
    LOVE_HIGHP_OR_MEDIUMP number thickness = mask * (0.18 + 0.82 * pow(rawDepth, 0.65));

    // G: capillary ground-soak halo derived from main pool bodies
    LOVE_HIGHP_OR_MEDIUMP number soak = smoothstep(0.14, 0.44, M) * borderMask;

    // B, A: finite-difference 2D gradient of domed liquid height, soft-saturated
    LOVE_HIGHP_OR_MEDIUMP number eps = 0.016;
    LOVE_HIGHP_OR_MEDIUMP number fxp = evalFluidField(p + vec2(eps, 0.0), variant, arch, seed).x * borderMask;
    LOVE_HIGHP_OR_MEDIUMP number fxn = evalFluidField(p - vec2(eps, 0.0), variant, arch, seed).x * borderMask;
    LOVE_HIGHP_OR_MEDIUMP number fyp = evalFluidField(p + vec2(0.0, eps), variant, arch, seed).x * borderMask;
    LOVE_HIGHP_OR_MEDIUMP number fyn = evalFluidField(p - vec2(0.0, eps), variant, arch, seed).x * borderMask;

    LOVE_HIGHP_OR_MEDIUMP number hxp = pow(clamp((fxp - 0.39) / 0.90, 0.0, 1.0), 0.42);
    LOVE_HIGHP_OR_MEDIUMP number hxn = pow(clamp((fxn - 0.39) / 0.90, 0.0, 1.0), 0.42);
    LOVE_HIGHP_OR_MEDIUMP number hyp = pow(clamp((fyp - 0.39) / 0.90, 0.0, 1.0), 0.42);
    LOVE_HIGHP_OR_MEDIUMP number hyn = pow(clamp((fyn - 0.39) / 0.90, 0.0, 1.0), 0.42);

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
