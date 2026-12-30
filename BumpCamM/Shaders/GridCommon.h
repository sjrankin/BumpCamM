/// Color and height math shared by the render and compute shaders, so the shapes, the wireframes
/// and the CPU tour all see the same relief.
#ifndef GridCommon_h
#define GridCommon_h

#include <metal_stdlib>
#include "ShaderTypes.h"
using namespace metal;

/// Converts an sRGB encoded color to linear light.
inline float3 srgbToLinear(float3 c) {
    float3 high = pow((c + 0.055) / 1.055, float3(2.4));
    float3 low = c / 12.92;
    return select(low, high, c > 0.04045);
}

/// Converts RGB to hue, saturation and value, each 0...1.
inline float3 rgbToHSV(float3 c) {
    float4 k = float4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
    float4 p = mix(float4(c.bg, k.wz), float4(c.gb, k.xy), step(c.b, c.g));
    float4 q = mix(float4(p.xyw, c.r), float4(c.r, p.yzx), step(p.x, c.r));
    float d = q.x - min(q.w, q.y);
    float e = 1.0e-10;
    return float3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

/// The channel of `c` chosen by `mode` (the raw values of `ChannelMode`).
inline float selectedValue(float3 c, int mode) {
    switch (mode) {
    case 1: return dot(c, float3(0.299, 0.587, 0.114));
    case 2: return c.r;
    case 3: return c.g;
    case 4: return c.b;
    case 5: return rgbToHSV(c).y;
    // Colorfulness: saturation weighted by brightness (max - min), so dark pixels stay low.
    case 6: return max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
    case 7: return rgbToHSV(c).x;
    default: return 0.0;
    }
}

/// Relative height 0...1 for a color. "None" stays flat; otherwise the value may be inverted.
inline float heightValue(float3 c, constant GridUniforms &grid) {
    if (grid.heightMode == 0) { return 0.0; }
    float value = saturate(selectedValue(c, grid.heightMode));
    return grid.heightInvert != 0 ? 1.0 - value : value;
}

/// The multiple of the shape size given to a color, for its channel value of 0 to 1: 1 for
/// "None"; 0.2 (so no shape disappears) to 1 when reducing; 1 to 2 when enlarging.
inline float sizeScale(float3 c, constant GridUniforms &grid) {
    if (grid.sizeMode == 0) { return 1.0; }
    float value = saturate(selectedValue(c, grid.sizeMode));
    return grid.sizeEnlarge != 0 ? 1.0 + value : mix(0.2, 1.0, value);
}

/// A cell's color after the color mode (grayscale or posterized) has been applied.
inline float3 cellColor(texture2d<float, access::read> cells, uint2 cell,
                        constant GridUniforms &grid) {
    float3 c = cells.read(cell).rgb;
    if (grid.colorMode == 1) {
        c = float3(dot(c, float3(0.299, 0.587, 0.114)));
    } else if (grid.colorMode == 2) {
        c = floor(c * grid.levels + 0.5) / grid.levels;
    }
    return c;
}

/// Height in scene units of a node, clamped to the grid.
inline float nodeHeight(texture2d<float, access::read> cells, int2 node,
                        constant GridUniforms &grid) {
    int2 clamped = clamp(node, int2(0), int2(grid.gridSize) - 1);
    return heightValue(cellColor(cells, uint2(clamped), grid), grid) * grid.heightAmount;
}

#endif
