//
//  Shimmer.metal
//  MusicCollection
//
//  Iridescent rainbow band plus a diagonal glare streak, both driven by tilt.
//  Used from SwiftUI via .colorEffect(ShaderLibrary.shimmer(...)).
//

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

[[ stitchable ]] half4 shimmer(float2 pos, half4 color, float2 size, float2 tilt) {
    float2 uv = pos / size;

    // A diagonal band whose phase slides as the device tilts.
    float band = uv.x * 0.7 + uv.y * 0.5 + tilt.x * 1.2 + tilt.y * 1.2;

    // Cosine palette: R, G and B are offset by a third of a cycle each.
    float3 rainbow = 0.5 + 0.5 * cos(6.2831 * (band + float3(0.0, 0.33, 0.67)));

    // A sharp diagonal highlight that sweeps across with roll.
    float glare = pow(saturate(1.0 - abs(uv.x + uv.y - 1.0 - tilt.x * 2.0) * 3.0), 6.0);

    // Colors are premultiplied, so scale the added light by alpha.
    half3 light = half3(rainbow * 0.18 + glare * 0.5) * color.a;
    return half4(color.rgb + light, color.a);
}
