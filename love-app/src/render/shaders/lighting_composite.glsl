#ifdef PIXEL
// Dynamic 2D Lighting & Biome Atmosphere Composite (OpenGL ES & Desktop safe).
// Combines ambient sky tint, directional atmospheric gradient, additive half-res lightmap
// with soft highlight rolloff, subtle colored light scatter, and micro contrast/saturation.

extern Image u_lightMap;
extern vec3 u_ambientColor;
extern vec3 u_skyTint;
extern vec2 u_skyDir;
extern number u_skyGrad;
extern number u_litBoost;
extern number u_contrast;
extern number u_saturation;

vec4 effect(vec4 _color, Image tex, vec2 texture_coords, vec2 _screen_coords)
{
    vec4 scene = Texel(tex, texture_coords);
    vec3 dynLight = Texel(u_lightMap, texture_coords).rgb;

    vec2 centered = texture_coords - vec2(0.5);
    LOVE_HIGHP_OR_MEDIUMP number skyFactor = clamp(0.5 + dot(centered, u_skyDir) * 0.9, 0.0, 1.0);
    vec3 skyMul = mix(vec3(1.0 - u_skyGrad), mix(vec3(1.0), u_skyTint, 0.45) * (1.0 + u_skyGrad), skyFactor);
    vec3 ambient = u_ambientColor * skyMul;

    vec3 rawLight = ambient + dynLight * u_litBoost;
    vec3 over = max(rawLight - vec3(1.05), vec3(0.0));
    vec3 lightEnergy = min(rawLight, vec3(1.05)) + over / (vec3(1.0) + over * 1.45);

    vec3 lit = scene.rgb * lightEnergy;
    LOVE_HIGHP_OR_MEDIUMP number lightLum = dot(dynLight, vec3(0.299, 0.587, 0.114));
    lit += dynLight * (0.065 * smoothstep(0.18, 1.25, lightLum));

    LOVE_HIGHP_OR_MEDIUMP number luma = dot(lit, vec3(0.299, 0.587, 0.114));
    lit = mix(vec3(luma), lit, u_saturation);
    lit = (lit - vec3(0.46)) * u_contrast + vec3(0.46);

    return vec4(clamp(lit, 0.0, 1.0), scene.a);
}
#endif
