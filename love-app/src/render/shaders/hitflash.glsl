#ifdef PIXEL
extern number u_flash;
extern vec3 u_flashColor;

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords)
{
    vec4 raw = Texel(tex, texture_coords);
    if (raw.a <= 0.001) {
        return vec4(0.0);
    }

    // Exact creaturePalette() colors from src/render/creatureStyle.js
    const vec3 INK = vec3(12.0 / 255.0, 16.0 / 255.0, 26.0 / 255.0);          // #0c101a
    const vec3 FLASH_SHADE = vec3(200.0 / 255.0, 229.0 / 255.0, 1.0);        // #c8e5ff

    float distToInk = length(raw.rgb - INK);
    float notInk = smoothstep(0.055, 0.135, distToInk);

    float luma = dot(raw.rgb, vec3(0.299, 0.587, 0.114));
    float maxC = max(raw.r, max(raw.g, raw.b));
    float bright = luma * 0.65 + maxC * 0.35;
    float bodyT = smoothstep(0.26, 0.44, bright);

    vec3 flashTarget = mix(INK, mix(FLASH_SHADE, u_flashColor, bodyT), notInk);
    vec3 finalRgb = mix(raw.rgb, flashTarget, clamp(u_flash, 0.0, 1.0));
    return vec4(finalRgb * color.rgb, raw.a * color.a);
}
#endif
