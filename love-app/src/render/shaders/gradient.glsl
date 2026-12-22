#ifdef VERTEX
varying LOVE_HIGHP_OR_MEDIUMP vec2 v_worldPos;

vec4 position(mat4 transform_projection, vec4 vertex_position)
{
    v_worldPos = vertex_position.xy;
    return transform_projection * vertex_position;
}
#endif

#ifdef PIXEL
varying LOVE_HIGHP_OR_MEDIUMP vec2 v_worldPos;

extern number u_gradType; // 1.0 = linear, 2.0 = radial
extern LOVE_HIGHP_OR_MEDIUMP vec3 u_invRow0;
extern LOVE_HIGHP_OR_MEDIUMP vec3 u_invRow1;
extern LOVE_HIGHP_OR_MEDIUMP vec2 u_p0;
extern LOVE_HIGHP_OR_MEDIUMP vec2 u_p1;
extern LOVE_HIGHP_OR_MEDIUMP number u_r0;
extern LOVE_HIGHP_OR_MEDIUMP number u_r1;
extern number u_stopCount;
extern number u_stops[8];
extern vec4 u_colors[8];
extern number u_alpha;

vec4 sampleStops(number t)
{
    t = clamp(t, 0.0, 1.0);
    vec4 col = u_colors[0];
    if (t <= u_stops[0]) {
        return col;
    }
    for (int i = 0; i < 7; i++) {
        if (float(i) < u_stopCount - 1.5) {
            number s0 = u_stops[i];
            number s1 = u_stops[i + 1];
            if (t >= s0 && t <= s1) {
                number span = max(0.00001, s1 - s0);
                return mix(u_colors[i], u_colors[i + 1], (t - s0) / span);
            }
            col = u_colors[i + 1];
        }
    }
    return col;
}

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords)
{
    LOVE_HIGHP_OR_MEDIUMP vec2 p = vec2(
        dot(u_invRow0, vec3(v_worldPos, 1.0)),
        dot(u_invRow1, vec3(v_worldPos, 1.0))
    );

    LOVE_HIGHP_OR_MEDIUMP number t = 0.0;
    if (u_gradType < 1.5) {
        LOVE_HIGHP_OR_MEDIUMP vec2 d = u_p1 - u_p0;
        LOVE_HIGHP_OR_MEDIUMP number lenSq = max(0.00001, dot(d, d));
        t = dot(p - u_p0, d) / lenSq;
    } else {
        LOVE_HIGHP_OR_MEDIUMP vec2 f = u_p1 - u_p0;
        LOVE_HIGHP_OR_MEDIUMP vec2 d = p - u_p0;
        LOVE_HIGHP_OR_MEDIUMP number dr = u_r1 - u_r0;
        LOVE_HIGHP_OR_MEDIUMP number A = dot(f, f) - dr * dr;
        LOVE_HIGHP_OR_MEDIUMP number B_half = -(dot(d, f) + u_r0 * dr);
        LOVE_HIGHP_OR_MEDIUMP number C = dot(d, d) - u_r0 * u_r0;

        if (abs(A) < 0.00001) {
            if (abs(B_half) < 0.00001) {
                t = 0.0;
            } else {
                t = -C / (2.0 * B_half);
            }
        } else {
            LOVE_HIGHP_OR_MEDIUMP number disc = B_half * B_half - A * C;
            if (disc < 0.0) {
                discard;
            }
            LOVE_HIGHP_OR_MEDIUMP number sq = sqrt(max(0.0, disc));
            LOVE_HIGHP_OR_MEDIUMP number t1 = (-B_half + sq) / A;
            LOVE_HIGHP_OR_MEDIUMP number t2 = (-B_half - sq) / A;
            if (A < 0.0) {
                LOVE_HIGHP_OR_MEDIUMP number tmp = t1;
                t1 = t2;
                t2 = tmp;
            }
            t = (u_r0 + t1 * dr >= 0.0) ? t1 : t2;
        }
    }

    vec4 g = sampleStops(t);
    return vec4(g.rgb, g.a * u_alpha);
}
#endif
