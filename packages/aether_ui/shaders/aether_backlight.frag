#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform vec4 uRadii; // TL, TR, BR, BL
uniform vec4 uTint;  // straight RGB, total power including source alpha
uniform vec2 uEnergy;
uniform float uSpread;
uniform float uInset;
uniform float uInner;
uniform float uContour;
uniform float uPulse;
out vec4 fragColor;

// Distances to each corner's quadrant also handle a single radius larger
// than half a side. Positive distances are outside the face.
float corner(vec2 p, float r) {
    vec2 q = p + vec2(r);
    return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

float roundedBox(vec2 p) {
    vec2 opposite = p - uSize;
    return max(max(corner(-p, uRadii.x),
                   corner(vec2(opposite.x, -p.y), uRadii.y)),
               max(corner(opposite, uRadii.z),
                   corner(vec2(-p.x, opposite.y), uRadii.w)));
}

// h^2 / (r^2 + h^2)^2 divided by its value at the output edge.
// The ratio form keeps intermediate values small on mobile GPUs.
float lambert(float r, float h) {
    float q = (uInset*uInset + h*h) / (r*r + h*h);
    return q*q;
}

void main() {
    vec2 p = FlutterFragCoord().xy;
    // Spatially varying emitters and native RSuperellipse contours carry
    // signed distance as a texture coordinate (4 texels per logical dp).
    float d = uContour > 0.5 ? p.x * 0.25 - uInner : roundedBox(p);
    float r = uInset + max(d, 0.0);
    vec2 flux = vec2(lambert(r, 0.48*uSpread), lambert(r, 1.18*uSpread));
    float alpha;
    if (uPulse >= 0.0) {
        float p = clamp(uPulse, 0.0, 1.0);
        float inv = 1.0 - p;
        float u = 1.0 - inv * inv * inv;
        float flash = smoothstep(0.0, 0.08, p) *
                      (1.0 - smoothstep(0.08, 0.42, p));
        float baseFlux = (0.14 + 0.58 * flash) * dot(uEnergy, flux);
        float x = max(d, 0.0);
        float wavePos = u * uSpread * 0.86;
        float waveSigma = max(1.0, uSpread * (0.11 + 0.10 * u));
        float z = (x - wavePos) / waveSigma;
        float wave = exp(-0.5 * z * z);
        float env = smoothstep(0.0, 0.09, p) *
                    (1.0 - smoothstep(0.55, 1.0, p));
        float waveFlux = (uEnergy.x + uEnergy.y) *
                         (0.78 * (1.0 - 0.30 * u)) * wave * env;
        float pulseMask = smoothstep(-uInner, 0.0, d) *
                          (1.0 - smoothstep(0.78*uSpread, uSpread, d));
        alpha = clamp(uTint.a * pulseMask * (baseFlux + waveFlux), 0.0, 1.0);
    } else {
        float mask = smoothstep(-uInner, 0.0, d) *
                     (1.0 - smoothstep(0.68*uSpread, uSpread, d));
        alpha = clamp(uTint.a * mask * dot(uEnergy, flux), 0.0, 1.0);
    }
    fragColor = vec4(uTint.rgb * alpha, alpha);
}
