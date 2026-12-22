#ifdef PIXEL
extern vec2 u_dir;         // (1/w, 0) for pass 1, (0, 1/h) for pass 2
extern number u_radius;    // e.g. 3.5 or 4.5
extern number u_isFinal;   // 0.0 on horizontal pass, 1.0 on vertical pass
extern number u_zoom;      // e.g. 1.012 or 1.015
extern number u_brightness;
extern number u_saturation;
extern number u_contrast;

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords)
{
    vec2 uv = texture_coords;
    if (u_isFinal > 0.5 && u_zoom > 1.0) {
        uv = (uv - vec2(0.5)) / u_zoom + vec2(0.5);
    }

    vec2 stepUv = u_dir * (u_radius * 0.42);

    // 9-tap separable Gaussian blur (weights sum to 1.0)
    vec4 acc = vec4(0.0);
    acc += Texel(tex, clamp(uv - stepUv * 4.0, 0.0, 1.0)) * 0.026;
    acc += Texel(tex, clamp(uv - stepUv * 3.0, 0.0, 1.0)) * 0.064;
    acc += Texel(tex, clamp(uv - stepUv * 2.0, 0.0, 1.0)) * 0.121;
    acc += Texel(tex, clamp(uv - stepUv * 1.0, 0.0, 1.0)) * 0.176;
    acc += Texel(tex, clamp(uv,                 0.0, 1.0)) * 0.226;
    acc += Texel(tex, clamp(uv + stepUv * 1.0, 0.0, 1.0)) * 0.176;
    acc += Texel(tex, clamp(uv + stepUv * 2.0, 0.0, 1.0)) * 0.121;
    acc += Texel(tex, clamp(uv + stepUv * 3.0, 0.0, 1.0)) * 0.064;
    acc += Texel(tex, clamp(uv + stepUv * 4.0, 0.0, 1.0)) * 0.026;

    vec3 rgb = acc.rgb;
    if (u_isFinal > 0.5) {
        // W3C CSS filter parity: brightness -> saturate -> contrast
        rgb *= u_brightness;
        number luma = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
        rgb = mix(vec3(luma), rgb, u_saturation);
        rgb = clamp((rgb - 0.5) * u_contrast + 0.5, 0.0, 1.0);
    }

    return vec4(rgb, 1.0) * color;
}
#endif
