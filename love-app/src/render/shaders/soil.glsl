#ifdef PIXEL
extern LOVE_HIGHP_OR_MEDIUMP vec2 u_worldOrigin;
extern LOVE_HIGHP_OR_MEDIUMP number u_chunkSize;
extern vec3 u_low;
extern vec3 u_high;
extern vec3 u_soil;
extern LOVE_HIGHP_OR_MEDIUMP number u_seed;
extern number u_material; // 0=grass/scree, 1=sand, 2=basalt, 3=paving/ruins, 4=ash

LOVE_HIGHP_OR_MEDIUMP number hash21(LOVE_HIGHP_OR_MEDIUMP vec2 p, LOVE_HIGHP_OR_MEDIUMP number seed)
{
    LOVE_HIGHP_OR_MEDIUMP vec3 p3 = fract(vec3(p.xyx) * 0.1031 + seed * 0.0173);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

LOVE_HIGHP_OR_MEDIUMP number valueNoise(LOVE_HIGHP_OR_MEDIUMP vec2 x, LOVE_HIGHP_OR_MEDIUMP number scale, LOVE_HIGHP_OR_MEDIUMP number seed)
{
    LOVE_HIGHP_OR_MEDIUMP vec2 p = x / scale;
    LOVE_HIGHP_OR_MEDIUMP vec2 g = floor(p);
    LOVE_HIGHP_OR_MEDIUMP vec2 u = p - g;
    u = u * u * (3.0 - 2.0 * u);

    LOVE_HIGHP_OR_MEDIUMP number a = hash21(g, seed);
    LOVE_HIGHP_OR_MEDIUMP number b = hash21(g + vec2(1.0, 0.0), seed);
    LOVE_HIGHP_OR_MEDIUMP number c = hash21(g + vec2(0.0, 1.0), seed);
    LOVE_HIGHP_OR_MEDIUMP number d = hash21(g + vec2(1.0, 1.0), seed);

    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

LOVE_HIGHP_OR_MEDIUMP number pathDistance(LOVE_HIGHP_OR_MEDIUMP vec2 pos)
{
    LOVE_HIGHP_OR_MEDIUMP number trail = pos.y - sin(pos.x / 390.0) * 86.0 - sin(pos.x / 970.0) * 75.0;
    LOVE_HIGHP_OR_MEDIUMP number branch = pos.x - 220.0 - sin(pos.y / 490.0) * 115.0;
    LOVE_HIGHP_OR_MEDIUMP number d1 = abs(mod(trail + 600.0, 1200.0) - 600.0);
    LOVE_HIGHP_OR_MEDIUMP number d2 = abs(mod(branch + 850.0, 1700.0) - 850.0) * 1.3;
    return min(d1, d2);
}

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords)
{
    LOVE_HIGHP_OR_MEDIUMP vec2 worldPos = u_worldOrigin + texture_coords * u_chunkSize;

    LOVE_HIGHP_OR_MEDIUMP number broad = valueNoise(worldPos, 280.0, u_seed);
    LOVE_HIGHP_OR_MEDIUMP number fine = valueNoise(worldPos, 61.0, u_seed + 1.0);
    LOVE_HIGHP_OR_MEDIUMP number grain = hash21(floor(worldPos * 0.5), u_seed + 2.0);

    LOVE_HIGHP_OR_MEDIUMP number mixVal = broad * 0.7 + fine * 0.3;
    if (u_material > 0.5 && u_material < 1.5) {
        mixVal += sin(worldPos.y / 69.0 + sin(worldPos.x / 310.0) * 2.0) * 0.19;
    } else if (u_material > 3.5) {
        mixVal = clamp(mixVal + (fine - 0.5) * 0.22, 0.0, 1.0);
    }
    vec3 baseCol = u_low + (u_high - u_low) * mixVal;

    LOVE_HIGHP_OR_MEDIUMP number trail = 0.0;
    if (u_material > 3.5) {
        // ashlands: compacted ash trail + dark cinder hollows
        LOVE_HIGHP_OR_MEDIUMP number pd = pathDistance(worldPos);
        trail = clamp((46.0 + fine * 22.0 - pd) / 26.0, 0.0, 1.0) * 0.52 + max(0.0, (0.38 - fine) * 0.85);
    } else if (u_material > 2.5) {
        // paving / ruins: eroded soil patches instead of roads
        trail = max(0.0, (fine - 0.48) * 1.7);
    } else {
        LOVE_HIGHP_OR_MEDIUMP number pd = pathDistance(worldPos);
        trail = clamp((49.0 + fine * 25.0 - pd) / 26.0, 0.0, 1.0);
        if (u_material > 0.5) {
            trail *= 0.16; // sand or basalt
        }
    }

    vec3 col = mix(baseCol, u_soil, clamp(trail * 0.78, 0.0, 1.0));
    col += (grain - 0.5) * (7.0 / 255.0);
    return vec4(clamp(col, 0.0, 1.0), 1.0) * color;
}
#endif
