//
//  LidGlare.metal
//  MusicCollection
//
//  Light on a clear polystyrene lid: a broad soft reflection of a window, a
//  crisp highlight with a hint of color fringing, and faint hairline scratches
//  that only show where the light catches them. All of it slides with tilt.
//  Used from SwiftUI via .colorEffect(ShaderLibrary.lidGlare(...)).
//

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static float hash(float2 p) {
    return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453);
}

/// Distance from p to the segment from a to b.
static float segmentDistance(float2 p, float2 a, float2 b) {
    float2 pa = p - a, ba = b - a;
    float h = saturate(dot(pa, ba) / dot(ba, ba));
    return length(pa - ba * h);
}

/// Sparse short scratches: each cell of a grid may hold one, at a random
/// angle, and neighboring cells are checked so scratches can cross cell edges.
static float scratches(float2 pos) {
    const float cell = 46.0;
    float2 base = floor(pos / cell);
    float result = 0.0;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            float2 id = base + float2(x, y);
            float present = hash(id + 3.1);
            if (present < 0.7) continue;

            float2 center = (id + float2(hash(id), hash(id + 7.7))) * cell;
            float angle = hash(id + 1.3) * 3.1416;
            float halfLength = mix(3.0, 11.0, hash(id + 5.9));
            float2 dir = float2(cos(angle), sin(angle)) * halfLength;

            float d = segmentDistance(pos, center - dir, center + dir);
            result = max(result, (1.0 - smoothstep(0.0, 0.45, d)) * mix(0.3, 1.0, present));
        }
    }
    return result;
}

[[ stitchable ]] half4 lidGlare(float2 pos, half4 color, float2 size, float2 tilt) {
    float2 uv = pos / size;

    // Glossy plastic reflects more as it turns away from the viewer (Fresnel).
    float fresnel = 1.0 + 4.0 * dot(tilt, tilt);

    // Position along a diagonal running from the top left to the bottom right,
    // shifted by tilt so reflections slide across the lid.
    float t = uv.x * 0.55 + uv.y * 0.85 + tilt.x * 1.6 - tilt.y * 1.6;

    // A wide, soft-edged band: the reflection of a window or softbox.
    float window = smoothstep(0.05, 0.3, t) * (1.0 - smoothstep(0.35, 0.7, t));

    // A thin, bright highlight, sampled slightly apart per channel so its
    // edges pick up a faint fringe of color, as real polystyrene does.
    float3 streakOffset = float3(-0.004, 0.0, 0.004);
    float3 streak = exp(-pow((t - 0.95 + streakOffset) * 30.0, 2.0));

    // Scratches catch light mostly inside the reflections.
    float catchLight = 0.12 + window * 1.4 + streak.g * 2.0;
    float scuffs = scratches(pos) * catchLight * 0.045;

    // The lid's molded perimeter: a beveled outer corner and the inner face
    // of its wall. Each side catches the light only while it faces the light,
    // which sits up and to the left and swings with tilt.
    float2 toEdge = min(pos, size - pos);
    float edgeDistance = min(toEdge.x, toEdge.y);
    float2 normal = toEdge.x < toEdge.y
        ? float2(pos.x < size.x * 0.5 ? -1.0 : 1.0, 0.0)
        : float2(0.0, pos.y < size.y * 0.5 ? -1.0 : 1.0);
    float2 lightDirection = normalize(float2(-0.55 - tilt.x * 2.5, -0.85 + tilt.y * 2.5));
    float facing = saturate(dot(normal, lightDirection));
    float bevel = 1.0 - smoothstep(0.0, 1.6, edgeDistance);
    float innerWall = exp(-pow((edgeDistance - 3.0) / 0.5, 2.0));
    float rimLight = (bevel * 0.5 + innerWall * 0.18) * (0.15 + 0.85 * facing);

    // A slight rainbow inside the glare. The hue cycles across the reflection
    // (cosine palette: R, G and B a third of a cycle apart) and drifts a little
    // along it, so color only appears where light is already being reflected.
    float hue = t * 2.2 + (uv.x - uv.y) * 0.35;
    float3 rainbow = 0.5 + 0.5 * cos(6.2831 * (hue + float3(0.0, 0.33, 0.67)));
    float3 windowTint = mix(float3(1.0), rainbow * 1.6, 0.7);

    // A wider, faint halo of spectral color either side of the highlight,
    // like light spreading through a prism.
    float halo = exp(-pow((t - 0.95) * 9.0, 2.0)) * (1.0 - streak.g);
    float3 haloColor = 0.5 + 0.5 * cos(6.2831 * ((t - 0.95) * 5.0 + float3(0.0, 0.33, 0.67)));

    float3 light = (window * 0.075 * windowTint + streak * 0.26 + halo * haloColor * 0.10) * fresnel
        + scuffs + rimLight + 0.012;

    // Colors are premultiplied, so scale the added light by alpha.
    return half4(color.rgb + half3(light) * color.a, color.a);
}
