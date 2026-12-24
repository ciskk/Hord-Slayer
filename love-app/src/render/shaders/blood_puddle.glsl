#ifdef PIXEL
// Runtime physical blood puddle shading (single texture fetch, full auto-batching for crimson puddles).
// Vertex color channels:
//   R = dryness (0.0 fresh glossy -> 1.0 coagulated oxidized dark rust-crimson)
//   G = shadeVar (0.0..1.0 subtle arterial/venous tone variety)
//   B = rotAngle / (2*PI) (for world-space consistent top-left skylight specular)
//   A = fade (1.0 during 0..7s -> 0.0 at 10.0s, multiplied by biome crossfade)

extern number u_useTint;
extern vec3 u_tintColor;

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords)
{
    LOVE_HIGHP_OR_MEDIUMP number fade = clamp(color.a, 0.0, 1.0);
    if (fade <= 0.001) {
        return vec4(0.0);
    }

    vec4 s = Texel(tex, texture_coords);
    number thickness = s.r;
    number soak = s.g;
    vec2 localN = s.ba * 2.0 - 1.0;

    number dryness = clamp(color.r, 0.0, 1.0);
    number shadeVar = color.g;
    LOVE_HIGHP_OR_MEDIUMP number rotAngle = color.b * 6.2831853;

    // 1. Natural soaking evaporation (7s -> 10s): thin margins & small droplets vanish before core
    number evap = (1.0 - fade) * 0.46;
    number effThick = max(0.0, thickness - evap * (1.0 - thickness * 0.52));
    number liquidMask = smoothstep(0.02, 0.17, effThick);
    number depth = clamp((effThick - 0.16) / 0.84, 0.0, 1.0);
    number rim = smoothstep(0.05, 0.19, effThick) * (1.0 - smoothstep(0.19, 0.42, effThick));
    number fadeCurve = fade * fade * (3.0 - 2.0 * fade);

    // 2. Beer-Lambert optical absorption color + oxidation as blood coagulates
    vec3 fThin = vec3(0.56, 0.055, 0.062);
    vec3 fMid  = vec3(0.36, 0.022, 0.030);
    vec3 fCore = vec3(0.15, 0.010, 0.016);

    vec3 dThin = vec3(0.27, 0.052, 0.044);
    vec3 dMid  = vec3(0.18, 0.026, 0.024);
    vec3 dCore = vec3(0.10, 0.014, 0.015);

    vec3 thinCol = mix(fThin, dThin, dryness);
    vec3 midCol  = mix(fMid,  dMid,  dryness);
    vec3 coreCol = mix(fCore, dCore, dryness);

    vec3 liquidRGB = (depth < 0.45)
        ? mix(thinCol, midCol, depth / 0.45)
        : mix(midCol, coreCol, (depth - 0.45) / 0.55);

    // Subtle arterial / venous hue richness per puddle
    number toneShift = 1.0 + (shadeVar - 0.5) * 0.10;
    liquidRGB *= vec3(toneShift, mix(1.0, 0.92, shadeVar), mix(0.95, 1.06, shadeVar));

    // Slightly darkened surface-tension meniscus rim
    liquidRGB *= mix(1.0, 0.72, rim);

    // Optional custom tint path (rare non-crimson splatters)
    if (u_useTint > 0.5) {
        vec3 tThin = min(vec3(1.0), u_tintColor * 1.45);
        vec3 tMid  = u_tintColor;
        vec3 tCore = u_tintColor * 0.42;
        liquidRGB = (depth < 0.45)
            ? mix(tThin, tMid, depth / 0.45)
            : mix(tMid, tCore, (depth - 0.45) / 0.55);
        liquidRGB *= mix(1.0, 0.72, rim);
    }

    // 3. World-space wet specular sheen (top-left skylight, fades as blood dries)
    LOVE_HIGHP_OR_MEDIUMP number cs = cos(rotAngle);
    LOVE_HIGHP_OR_MEDIUMP number sn = sin(rotAngle);
    vec2 worldN = vec2(localN.x * cs - localN.y * sn, localN.x * sn + localN.y * cs);
    vec3 N = normalize(vec3(worldN * 1.45, 1.0));
    vec3 L = normalize(vec3(-0.55, -0.68, 0.48));
    vec3 H = normalize(L + vec3(0.0, 0.0, 1.0));

    number ndl = clamp(dot(N, L), 0.0, 1.0);
    liquidRGB *= (0.90 + 0.18 * ndl);

    number spec = pow(max(0.0, dot(N, H)), 36.0);
    number wetness = (1.0 - dryness) * (1.0 - dryness);
    number wetArea = smoothstep(0.12, 0.45, depth);
    vec3 specCol = (u_useTint > 0.5) ? mix(u_tintColor, vec3(1.0), 0.65) : vec3(0.92, 0.58, 0.60);
    liquidRGB += specCol * spec * wetness * wetArea * 0.42;

    // 4. Composite crisp liquid over soft capillary ground-soak halo
    vec3 soakRGB = (u_useTint > 0.5) ? (u_tintColor * 0.25) : vec3(0.09, 0.016, 0.016);
    number soakA = soak * (1.0 - liquidMask * 0.85) * 0.30 * fadeCurve * (0.70 + 0.30 * dryness);
    number liquidA = liquidMask * mix(0.72, 0.93, depth) * mix(1.0, 0.82, dryness) * fadeCurve;

    number outA = liquidA + soakA * (1.0 - liquidA);
    if (outA <= 0.001) {
        return vec4(0.0);
    }
    vec3 outRgb = (liquidRGB * liquidA + soakRGB * soakA * (1.0 - liquidA)) / outA;
    return vec4(clamp(outRgb, 0.0, 1.0), clamp(outA, 0.0, 1.0));
}
#endif
