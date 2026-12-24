#ifdef PIXEL
extern LOVE_HIGHP_OR_MEDIUMP vec2 u_texelSize;
extern vec3 u_shadowColor;
extern number u_shadowAlpha;

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords)
{
    number c  = Texel(tex, texture_coords).a;
    LOVE_HIGHP_OR_MEDIUMP vec2 o = u_texelSize * 1.25;
    number s1 = Texel(tex, texture_coords + vec2( o.x,  o.y)).a;
    number s2 = Texel(tex, texture_coords + vec2(-o.x,  o.y)).a;
    number s3 = Texel(tex, texture_coords + vec2( o.x, -o.y)).a;
    number s4 = Texel(tex, texture_coords + vec2(-o.x, -o.y)).a;
    number soft = c * 0.40 + (s1 + s2 + s3 + s4) * 0.15;
    return vec4(u_shadowColor, clamp(soft * u_shadowAlpha * color.a, 0.0, 0.85));
}
#endif
