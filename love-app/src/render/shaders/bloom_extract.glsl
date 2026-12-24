#ifdef PIXEL
// Selective Chroma-Weighted Bloom Extract (OpenGL ES & Desktop safe).
// Emphasizes colorful arcane spells, fire, altar beams, lasers and chests while suppressing
// pure white hit-flash silhouettes and crisp damage numbers.

extern number u_threshold;
extern number u_knee;

vec4 effect(vec4 _color, Image tex, vec2 texture_coords, vec2 _screen_coords)
{
    vec3 rgb = Texel(tex, texture_coords).rgb;
    LOVE_HIGHP_OR_MEDIUMP number maxC = max(rgb.r, max(rgb.g, rgb.b));
    LOVE_HIGHP_OR_MEDIUMP number minC = min(rgb.r, min(rgb.g, rgb.b));
    LOVE_HIGHP_OR_MEDIUMP number sat = (maxC > 0.001) ? ((maxC - minC) / maxC) : 0.0;
    LOVE_HIGHP_OR_MEDIUMP number energy = maxC * (0.58 + 0.52 * sat);
    LOVE_HIGHP_OR_MEDIUMP number soft = clamp((energy - u_threshold + u_knee) / max(0.001, 2.0 * u_knee), 0.0, 1.0);
    LOVE_HIGHP_OR_MEDIUMP number contrib = max(energy - u_threshold, 0.0) + soft * soft * (u_knee * 0.5);
    LOVE_HIGHP_OR_MEDIUMP number weight = contrib / max(energy, 0.0001);
    vec3 outRgb = rgb * min(weight, 1.15) * (0.38 + 0.80 * sat);
    return vec4(clamp(outRgb, 0.0, 1.0), 1.0);
}
#endif
