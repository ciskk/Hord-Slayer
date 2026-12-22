#ifdef PIXEL
extern number u_desat;      // 1.0 = full grayscale, 0.0 = original color
extern number u_contrast;   // e.g. 1.08
extern number u_brightness; // e.g. 0.92

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords)
{
    vec4 raw = Texel(tex, texture_coords);
    if (raw.a <= 0.001) {
        return vec4(0.0);
    }

    // Unpremultiply from offscreen transparent canvas
    vec3 rgb = raw.rgb / raw.a;
    number luma = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
    rgb = mix(rgb, vec3(luma), clamp(u_desat, 0.0, 1.0));
    rgb = clamp((rgb - 0.5) * u_contrast + 0.5, 0.0, 1.0) * u_brightness;

    number outA = raw.a * color.a;
    return vec4(rgb * color.rgb * outA, outA);
}
#endif
