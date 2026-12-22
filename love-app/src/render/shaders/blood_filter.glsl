#ifdef PIXEL
extern LOVE_HIGHP_OR_MEDIUMP vec2 u_res;
extern number u_opacity;
extern LOVE_HIGHP_OR_MEDIUMP number u_time;

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords)
{
    LOVE_HIGHP_OR_MEDIUMP vec2 sc = screen_coords;
    LOVE_HIGHP_OR_MEDIUMP vec2 halfRes = max(vec2(1.0), u_res * 0.5);
    LOVE_HIGHP_OR_MEDIUMP number maxDist = length(halfRes);

    // deathHeartbeatMedium: 2.8s period, opacity 0.44..0.60, scale 1.0..1.015
    number wave = 0.5 - 0.5 * cos(u_time * (6.2831853 / 2.8));
    number pulseOp = clamp(u_opacity, 0.0, 1.0) * (0.44 + 0.16 * wave);
    number scale = 1.0 + 0.015 * wave;

    LOVE_HIGHP_OR_MEDIUMP number dist = length((sc - halfRes) / scale) / max(1.0, maxDist);

    // #blood-screen-filter: rgba(139,0,0,0.15) 15% -> rgba(60,0,0,0.82) 70% -> #150000 100%
    vec4 c0 = vec4(139.0 / 255.0, 0.0, 0.0, 0.15);
    vec4 c1 = vec4(60.0 / 255.0, 0.0, 0.0, 0.82);
    vec4 c2 = vec4(21.0 / 255.0, 0.0, 0.0, 1.0);

    vec4 gradCol;
    if (dist <= 0.15) {
        gradCol = c0;
    } else if (dist <= 0.70) {
        number k = (dist - 0.15) / (0.70 - 0.15);
        gradCol = mix(c0, c1, k);
    } else {
        number k = clamp((dist - 0.70) / (1.0 - 0.70), 0.0, 1.0);
        gradCol = mix(c1, c2, k);
    }

    // Premultiplied multiply output: dst * mix(1, gradCol.rgb, gradCol.a * pulseOp)
    vec3 outRgb = mix(vec3(1.0), gradCol.rgb, gradCol.a * pulseOp);
    return vec4(outRgb, 1.0);
}
#endif
