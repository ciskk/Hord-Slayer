#ifdef PIXEL
extern LOVE_HIGHP_OR_MEDIUMP vec2 u_res;
extern number u_intensity;

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords)
{
    LOVE_HIGHP_OR_MEDIUMP vec2 sc = screen_coords;
    LOVE_HIGHP_OR_MEDIUMP vec2 halfRes = max(vec2(1.0), u_res * 0.5);
    LOVE_HIGHP_OR_MEDIUMP number maxDist = length(halfRes);
    LOVE_HIGHP_OR_MEDIUMP number dist = length(sc - halfRes) / max(1.0, maxDist);

    // #vignette CSS: transparent 55%, rgba(6,8,14,0.22) 82%, rgba(2,3,6,0.45) 100%
    vec4 col = vec4(0.0);
    if (dist > 0.55) {
        if (dist <= 0.82) {
            number k = (dist - 0.55) / (0.82 - 0.55);
            vec4 c1 = vec4(6.0 / 255.0, 8.0 / 255.0, 14.0 / 255.0, 0.22);
            col = mix(vec4(c1.rgb, 0.0), c1, k);
        } else {
            number k = clamp((dist - 0.82) / (1.0 - 0.82), 0.0, 1.0);
            vec4 c1 = vec4(6.0 / 255.0, 8.0 / 255.0, 14.0 / 255.0, 0.22);
            vec4 c2 = vec4(2.0 / 255.0, 3.0 / 255.0, 6.0 / 255.0, 0.45);
            col = mix(c1, c2, k);
        }
    }
    col.a *= clamp(u_intensity, 0.0, 2.0);
    return col * color;
}
#endif
