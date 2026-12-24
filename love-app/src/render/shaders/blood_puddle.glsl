#ifdef PIXEL
// Runtime physical fluid puddle shading — 7 distinct biological/arcane blood materials in 1 single auto-batched draw call.
// Vertex color packing (8-bit quantization safe with wide guardbands):
//   R = dryness (0.0 fresh/molten -> 1.0 coagulated/cooled/dried at ~5.5s)
//   G = (typeId + 0.12 + shadeVar * 0.76) / 8.0   (typeId in 0..6, shadeVar in 0..1)
//   B = (flipY < 0 ? 0.5 : 0.0) + (rotNorm * 0.48 + 0.01)
//   A = fade (1.0 during 0..7s -> 0.0 at 10.0s, multiplied by biome crossfade)

extern number u_useTint;
extern vec3 u_tintColor;
extern vec3 u_lightDir;
extern vec3 u_lightTint;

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

    // Decode packed vertex color attributes
    number dryness = clamp(color.r, 0.0, 1.0);
    number gScaled = color.g * 8.0;
    number typeId = floor(min(6.99, max(0.0, gScaled)));
    number shadeVar = clamp((gScaled - typeId - 0.12) / 0.76, 0.0, 1.0);

    number flipSign = (color.b >= 0.5) ? -1.0 : 1.0;
    number bHalf = (color.b >= 0.5) ? (color.b - 0.5) : color.b;
    number rotFrac = clamp((bHalf - 0.01) / 0.48, 0.0, 1.0);
    LOVE_HIGHP_OR_MEDIUMP number rotAngle = rotFrac * 6.2831853;

    // Correct baked normal Y when puddle is mirrored vertically before world rotation
    localN.y *= flipSign;

    // 1. Natural soaking evaporation (7s -> 10s): thin margins & fine droplets vanish first
    number evap = (1.0 - fade) * 0.46;
    number effThick = max(0.0, thickness - evap * (1.0 - thickness * 0.52));
    number liquidMask = smoothstep(0.02, 0.17, effThick);
    number depth = clamp((effThick - 0.16) / 0.84, 0.0, 1.0);
    number rim = smoothstep(0.05, 0.19, effThick) * (1.0 - smoothstep(0.19, 0.42, effThick));
    number fadeCurve = fade * fade * (3.0 - 2.0 * fade);

    // 2. Physical optical absorption palette per fluid group
    vec3 thinCol;
    vec3 midCol;
    vec3 coreCol;
    vec3 specCol;
    vec3 soakRGB;
    number specPow = 36.0;
    number specStrength = 0.40;
    number wetness = (1.0 - dryness) * (1.0 - dryness);
    number soakBaseA = 0.30;
    number liqAlphaScale = 1.0;
    number emissiveBoost = 0.0;

    if (typeId < 0.5) {
        // 0: CRIMSON — Living / Vampiric arterial-venous blood -> clotted rust-brown
        thinCol = mix(vec3(0.56, 0.055, 0.062), vec3(0.27, 0.082, 0.070), dryness);
        midCol  = mix(vec3(0.36, 0.024, 0.031), vec3(0.18, 0.043, 0.039), dryness);
        coreCol = mix(vec3(0.15, 0.012, 0.016), vec3(0.10, 0.024, 0.024), dryness);
        specCol = vec3(0.92, 0.58, 0.60);
        specStrength = 0.42;
        soakRGB = vec3(0.09, 0.016, 0.016);
    } else if (typeId < 1.5) {
        // 1: PUTRID — Necrotic zombie bile & olive-ochre sludge -> matte earthy stain
        thinCol = mix(vec3(0.306, 0.369, 0.141), vec3(0.165, 0.180, 0.098), dryness);
        midCol  = mix(vec3(0.176, 0.220, 0.078), vec3(0.110, 0.122, 0.071), dryness);
        coreCol = mix(vec3(0.071, 0.090, 0.031), vec3(0.059, 0.067, 0.039), dryness);
        specCol = vec3(0.612, 0.690, 0.392);
        specPow = 26.0;
        specStrength = 0.28;
        soakRGB = vec3(0.071, 0.082, 0.039);
        soakBaseA = 0.32;
    } else if (typeId < 2.5) {
        // 2: INSECT — Emerald venom (low shadeVar) <-> Parasite cyan-teal hemolymph (high shadeVar)
        number sub = smoothstep(0.38, 0.62, shadeVar);
        vec3 emThin = vec3(0.141, 0.580, 0.314);
        vec3 emMid  = vec3(0.055, 0.322, 0.176);
        vec3 emCore = vec3(0.024, 0.129, 0.075);

        vec3 teThin = vec3(0.094, 0.612, 0.565);
        vec3 teMid  = vec3(0.039, 0.329, 0.341);
        vec3 teCore = vec3(0.020, 0.129, 0.157);

        vec3 fThin = mix(emThin, teThin, sub);
        vec3 fMid  = mix(emMid,  teMid,  sub);
        vec3 fCore = mix(emCore, teCore, sub);

        thinCol = mix(fThin, fThin * vec3(0.52, 0.56, 0.50), dryness);
        midCol  = mix(fMid,  fMid  * vec3(0.50, 0.54, 0.48), dryness);
        coreCol = mix(fCore, fCore * vec3(0.55, 0.55, 0.52), dryness);
        specCol = mix(vec3(0.62, 0.94, 0.72), vec3(0.58, 0.94, 0.92), sub);
        specPow = 40.0;
        specStrength = 0.45;
        soakRGB = mix(vec3(0.025, 0.11, 0.055), vec3(0.020, 0.095, 0.110), sub);
        liqAlphaScale = 0.95;
    } else if (typeId < 3.5) {
        // 3: OIL — Viscous black hydraulic oil / wet concrete sludge -> matte soot
        thinCol = mix(vec3(0.180, 0.173, 0.169), vec3(0.114, 0.110, 0.110), dryness);
        midCol  = mix(vec3(0.082, 0.082, 0.094), vec3(0.067, 0.067, 0.075), dryness);
        coreCol = mix(vec3(0.027, 0.027, 0.035), vec3(0.027, 0.027, 0.031), dryness);
        specCol = vec3(0.56, 0.68, 0.86);
        specPow = 48.0;
        specStrength = 0.55;
        wetness = max(0.0, 1.0 - dryness * 0.85);
        soakRGB = vec3(0.035, 0.035, 0.042);
        soakBaseA = 0.38;
    } else if (typeId < 4.5) {
        // 4: MAGMA — Molten sulfur/lava cooling inward from thin rim into dark obsidian slag
        number localCool = clamp(dryness * 1.48 - depth * 0.52, 0.0, 1.0);
        number heat = (1.0 - localCool) * smoothstep(0.08, 0.72, depth);
        thinCol = mix(vec3(0.24, 0.09, 0.04), vec3(0.141, 0.094, 0.078), localCool);
        midCol  = mix(vec3(0.788, 0.251, 0.055), vec3(0.078, 0.055, 0.047), localCool);
        coreCol = mix(vec3(0.969, 0.533, 0.122), vec3(0.039, 0.031, 0.031), localCool);
        specCol = vec3(1.0, 0.72, 0.34);
        specPow = 22.0;
        specStrength = 0.18;
        emissiveBoost = heat;
        soakRGB = vec3(0.078, 0.047, 0.031);
        soakBaseA = 0.36;
    } else if (typeId < 5.5) {
        // 5: VOID — Deep abyssal amethyst ichor -> inky shadowy plum
        thinCol = mix(vec3(0.424, 0.173, 0.678), vec3(0.173, 0.078, 0.271), dryness);
        midCol  = mix(vec3(0.227, 0.067, 0.408), vec3(0.106, 0.043, 0.180), dryness);
        coreCol = mix(vec3(0.075, 0.020, 0.149), vec3(0.051, 0.020, 0.090), dryness);
        specCol = vec3(0.812, 0.651, 1.0);
        specPow = 38.0;
        specStrength = 0.38;
        soakRGB = vec3(0.071, 0.024, 0.125);
    } else {
        // 6: AETHER — Cold astral cyan-sapphire ectoplasm -> faint frost-blue mist residue
        thinCol = mix(vec3(0.141, 0.608, 0.769), vec3(0.086, 0.294, 0.388), dryness);
        midCol  = mix(vec3(0.059, 0.314, 0.459), vec3(0.051, 0.184, 0.259), dryness);
        coreCol = mix(vec3(0.024, 0.118, 0.200), vec3(0.027, 0.102, 0.149), dryness);
        specCol = vec3(0.612, 0.949, 1.0);
        specPow = 42.0;
        specStrength = 0.45;
        soakRGB = vec3(0.031, 0.106, 0.161);
        liqAlphaScale = 0.88;
        soakBaseA = 0.26;
    }

    vec3 liquidRGB = (depth < 0.45)
        ? mix(thinCol, midCol, depth / 0.45)
        : mix(midCol, coreCol, (depth - 0.45) / 0.55);

    // Subtle per-puddle tonal variation (skip strong shift on dual-tone INSECT)
    if (typeId < 1.5 || typeId > 2.5) {
        number toneShift = 1.0 + (shadeVar - 0.5) * 0.12;
        liquidRGB *= vec3(toneShift, 1.0 + (shadeVar - 0.5) * 0.06, 1.0 - (shadeVar - 0.5) * 0.06);
    }

    // Slightly darkened surface-tension meniscus rim
    liquidRGB *= mix(1.0, 0.70, rim);

    // Optional custom tint path (rare explicit hex splatters)
    if (u_useTint > 0.5) {
        vec3 tThin = min(vec3(1.0), u_tintColor * 1.45);
        vec3 tMid  = u_tintColor;
        vec3 tCore = u_tintColor * 0.42;
        liquidRGB = (depth < 0.45)
            ? mix(tThin, tMid, depth / 0.45)
            : mix(tMid, tCore, (depth - 0.45) / 0.55);
        liquidRGB *= mix(1.0, 0.72, rim);
        specCol = mix(u_tintColor, vec3(1.0), 0.65);
        soakRGB = u_tintColor * 0.25;
        emissiveBoost = 0.0;
    }

    // 3. World-space wet specular sheen (top-left skylight, fades as fluid dries/cools)
    LOVE_HIGHP_OR_MEDIUMP number cs = cos(rotAngle);
    LOVE_HIGHP_OR_MEDIUMP number sn = sin(rotAngle);
    vec2 worldN = vec2(localN.x * cs - localN.y * sn, localN.x * sn + localN.y * cs);
    vec3 N = normalize(vec3(worldN * 1.45, 1.0));
    vec3 rawL = (dot(u_lightDir, u_lightDir) > 0.001) ? u_lightDir : vec3(-0.55, -0.68, 0.48);
    vec3 L = normalize(rawL);
    vec3 lTint = (dot(u_lightTint, u_lightTint) > 0.001) ? u_lightTint : vec3(1.0);
    vec3 H = normalize(L + vec3(0.0, 0.0, 1.0));

    number ndl = clamp(dot(N, L), 0.0, 1.0);
    // Molten magma core stays self-lit while hot instead of darkening under diffuse shading
    number shadeMul = mix(0.90 + 0.18 * ndl, 1.08, emissiveBoost);
    liquidRGB *= shadeMul;

    number spec = pow(max(0.0, dot(N, H)), specPow);
    number wetArea = smoothstep(0.12, 0.45, depth);
    liquidRGB += specCol * mix(vec3(1.0), lTint, 0.55) * spec * wetness * wetArea * specStrength;

    // 4. Composite crisp liquid over soft capillary ground-soak halo
    number soakA = soak * (1.0 - liquidMask * 0.85) * soakBaseA * fadeCurve * (0.70 + 0.30 * dryness);
    number liquidA = liquidMask * mix(0.72, 0.93, depth) * mix(1.0, 0.82, dryness) * liqAlphaScale * fadeCurve;

    number outA = liquidA + soakA * (1.0 - liquidA);
    if (outA <= 0.001) {
        return vec4(0.0);
    }
    vec3 outRgb = (liquidRGB * liquidA + soakRGB * soakA * (1.0 - liquidA)) / outA;
    return vec4(clamp(outRgb, 0.0, 1.0), clamp(outA, 0.0, 1.0));
}
#endif
