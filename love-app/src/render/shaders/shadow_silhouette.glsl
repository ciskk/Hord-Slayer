#ifdef PIXEL
extern number u_alphaMin;
extern number u_alphaMax;

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords)
{
    number a = Texel(tex, texture_coords).a * color.a;
    number mask = smoothstep(u_alphaMin, u_alphaMax, a);
    if (mask <= 0.002) {
        return vec4(0.0);
    }
    return vec4(1.0, 1.0, 1.0, mask);
}
#endif
