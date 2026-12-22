#ifdef PIXEL
extern LOVE_HIGHP_OR_MEDIUMP vec2 u_res;
extern number u_alpha;
extern LOVE_HIGHP_OR_MEDIUMP number u_time;

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords)
{
    LOVE_HIGHP_OR_MEDIUMP vec2 sc = screen_coords;
    LOVE_HIGHP_OR_MEDIUMP vec2 halfRes = max(vec2(1.0), u_res * 0.5);
    LOVE_HIGHP_OR_MEDIUMP number maxDist = length(halfRes);
    LOVE_HIGHP_OR_MEDIUMP number dist = length(sc - halfRes) / max(1.0, maxDist);

    vec3 cyan = vec3(0.0, 206.0 / 255.0, 201.0 / 255.0);

    // Radial gradient: rgba(0,206,201,0.04) at 40% -> 0.18 at 100%
    number radK = clamp((dist - 0.40) / 0.60, 0.0, 1.0);
    number a = mix(0.04, 0.18, radK);

    // Edge distances for 6px solid border + 35px inset glow
    LOVE_HIGHP_OR_MEDIUMP number edgeX = min(sc.x, u_res.x - sc.x);
    LOVE_HIGHP_OR_MEDIUMP number edgeY = min(sc.y, u_res.y - sc.y);
    LOVE_HIGHP_OR_MEDIUMP number minEdge = min(edgeX, edgeY);

    if (minEdge <= 6.0) {
        a = max(a, 0.45);
    } else if (minEdge <= 41.0) {
        number g = 1.0 - (minEdge - 6.0) / 35.0;
        number shimmer = 0.92 + 0.08 * sin(u_time * 4.5);
        a += 0.30 * g * g * shimmer;
    }

    a *= clamp(u_alpha, 0.0, 1.0);
    return vec4(cyan, clamp(a, 0.0, 1.0)) * color;
}
#endif
