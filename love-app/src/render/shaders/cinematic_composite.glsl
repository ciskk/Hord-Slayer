#ifdef PIXEL
// Additive Selective Bloom + Volumetric Diagonal God Rays Composite (OpenGL ES & Desktop safe).

extern number u_enableBloom;
extern number u_bloomStrength;
extern number u_enableRays;
extern vec3 u_rayColor;
extern vec2 u_rayDir;
extern number u_rayStrength;
extern number u_time;

vec4 effect(vec4 _color, Image tex, vec2 texture_coords, vec2 _screen_coords)
{
    vec3 bloom = Texel(tex, texture_coords).rgb * (u_bloomStrength * u_enableBloom);
    vec3 rays = vec3(0.0);
    if (u_enableRays > 0.5 && u_rayStrength > 0.001) {
        vec2 uv = texture_coords;
        vec2 perpAxis = vec2(-u_rayDir.y, u_rayDir.x);
        LOVE_HIGHP_OR_MEDIUMP number perp = dot(uv - vec2(0.5), perpAxis);
        LOVE_HIGHP_OR_MEDIUMP number along = dot(uv, u_rayDir);
        LOVE_HIGHP_OR_MEDIUMP number w1 = 0.5 + 0.5 * sin(perp * 10.5 + u_time * 0.24);
        LOVE_HIGHP_OR_MEDIUMP number w2 = 0.5 + 0.5 * sin(perp * 18.0 - u_time * 0.17 + 1.9);
        LOVE_HIGHP_OR_MEDIUMP number w3 = 0.5 + 0.5 * sin(perp * 29.0 + u_time * 0.11 + 3.4);
        LOVE_HIGHP_OR_MEDIUMP number shafts = pow(clamp(w1 * 0.52 + w2 * 0.33 + w3 * 0.15, 0.0, 1.0), 1.45);
        LOVE_HIGHP_OR_MEDIUMP number originFade = smoothstep(1.22, 0.02, along);
        LOVE_HIGHP_OR_MEDIUMP number topFade = smoothstep(1.05, 0.0, uv.y * 0.85 + uv.x * 0.35);
        LOVE_HIGHP_OR_MEDIUMP number centerSoft = 0.70 + 0.30 * smoothstep(0.08, 0.58, length(uv - vec2(0.5)));
        rays = u_rayColor * (shafts * originFade * topFade * centerSoft * u_rayStrength);
    }
    return vec4(clamp(bloom + rays, 0.0, 1.0), 1.0);
}
#endif
