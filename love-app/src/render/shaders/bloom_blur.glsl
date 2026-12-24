#ifdef PIXEL
// Separable 5-tap Hardware-Bilinear Gaussian Bloom Blur (OpenGL ES & Desktop safe).

extern vec2 u_dir;

vec4 effect(vec4 _color, Image tex, vec2 texture_coords, vec2 _screen_coords)
{
    vec2 uv = texture_coords;
    vec3 acc = Texel(tex, uv).rgb * 0.2270;
    acc += Texel(tex, clamp(uv + u_dir * 1.41, 0.0, 1.0)).rgb * 0.3162;
    acc += Texel(tex, clamp(uv - u_dir * 1.41, 0.0, 1.0)).rgb * 0.3162;
    acc += Texel(tex, clamp(uv + u_dir * 3.27, 0.0, 1.0)).rgb * 0.0703;
    acc += Texel(tex, clamp(uv - u_dir * 3.27, 0.0, 1.0)).rgb * 0.0703;
    return vec4(acc, 1.0);
}
#endif
