// SPDX-License-Identifier: GPL-3.0-or-later
//
// Dark page: every colour keeps its hue and its vividness and has its lightness turned round.
//
// In HSL terms L becomes 1 - L while H and S stay. Because the chroma of a colour does not depend
// on which side of mid-lightness it is, this is the same as moving all three channels by one
// amount: 1 - (max + min). Black becomes white, white becomes black, and a pure red, blue or
// orange (lightness one half) stays exactly as it is. Applying it twice gives the original back,
// so the app can always find the ink that a wanted colour on the page comes from.
#include <flutter/runtime_effect.glsl>

uniform vec2 u_size;
uniform sampler2D u_texture_input;

out vec4 frag_color;

void main() {
  vec2 uv = FlutterFragCoord().xy / u_size;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  vec4 c = texture(u_texture_input, uv);
  if (c.a <= 0.0) {
    frag_color = vec4(0.0);
    return;
  }
  // The texture is premultiplied by alpha.
  vec3 rgb = c.rgb / c.a;
  float hi = max(rgb.r, max(rgb.g, rgb.b));
  float lo = min(rgb.r, min(rgb.g, rgb.b));
  rgb = clamp(rgb + (1.0 - hi - lo), 0.0, 1.0);
  frag_color = vec4(rgb * c.a, c.a);
}
