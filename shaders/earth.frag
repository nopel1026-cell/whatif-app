#include <flutter/runtime_effect.glsl>
uniform vec2 uSize;
uniform float uProgress;
uniform sampler2D uCurrent;
out vec4 fragColor;
void main() {
  vec2 p = FlutterFragCoord().xy / uSize * 2.0 - 1.0;
  float r = dot(p,p);
  float z = sqrt(max(0.0,1.0-r));
  float longitude = atan(p.x,max(z,0.00001)) / 6.2831853;
  vec2 uv = vec2(fract(0.44 + longitude + uProgress),0.5 + asin(clamp(p.y,-1.0,1.0))/3.14159265);
  vec3 c = texture(uCurrent,uv).rgb;
  c = mix(c,vec3(0.04,0.55,0.94),0.32);
  c = mix(c,vec3(0.78,0.94,1.0),0.09+0.79*pow(1.0-z,2.5));
  fragColor = vec4(c,1.0)*smoothstep(0.0,0.012,1.0-r);
}
