#ifdef PIXEL
extern number u_progress;

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords)
{
    number p = clamp(u_progress, 0.0, 1.0);
    // Cubic ease-in-out parity with CSS transition: opacity 2.2s cubic-bezier(0.4, 0, 0.2, 1)
    number eased = p * p * (3.0 - 2.0 * p);
    return vec4(0.0, 0.0, 0.0, eased) * color;
}
#endif
