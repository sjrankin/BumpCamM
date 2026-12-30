/// Compute kernels: demo pattern, source reduction and height read-back.
#include "GridCommon.h"

/// Draws the demo pattern: a colorful gradient with a bright disc.
kernel void demoPattern(texture2d<float, access::write> output [[texture(0)]],
                        uint2 position [[thread_position_in_grid]]) {
    float2 size = float2(output.get_width(), output.get_height());
    float u = position.x / size.x;
    float v = position.y / size.y;
    float3 color = 0.5 + 0.5 * sin(float3(u * 7.0 + v * 3.0,
                                          u * 4.0 - v * 6.0 + 2.0,
                                          u * 2.0 + v * 9.0 + 4.0));
    float2 offset = float2(u - 0.5, (v - 0.5) * 0.5625);
    float disc = 1.0 - smoothstep(0.18, 0.2, length(offset));
    output.write(float4(mix(color, float3(1.0), disc), 1.0), position);
}

/// Reduces the source (still image or camera frame) to one pixel per grid cell by averaging a
/// block of samples taken in sRGB space.
kernel void pixellate(texture2d<float, access::sample> source [[texture(0)]],
                      texture2d<float, access::write> output [[texture(1)]],
                      constant PixellateUniforms &uniforms [[buffer(0)]],
                      uint2 position [[thread_position_in_grid]]) {
    constexpr sampler linearSampler(filter::linear, mip_filter::linear, address::clamp_to_edge);
    constexpr int taps = 6;
    float2 cellUV = 1.0 / uniforms.gridSize;
    float2 uv = (float2(position) + 0.5) * cellUV;
    // Mip level that makes each tap already cover about 1/taps of a cell.
    float lod = uniforms.hasMipmaps != 0
        ? max(log2(uniforms.sourceSize.x / uniforms.gridSize.x / float(taps)), 0.0f)
        : 0.0f;
    float3 sum = float3(0.0);
    for (int y = 0; y < taps; y++) {
        for (int x = 0; x < taps; x++) {
            float2 point = uv + ((float2(x, y) + 0.5) / float(taps) - 0.5) * cellUV;
            if (uniforms.flipX != 0) { point.x = 1.0 - point.x; }
            if (uniforms.flipY != 0) { point.y = 1.0 - point.y; }
            sum += source.sample(linearSampler, point, level(lod)).rgb;
        }
    }
    output.write(float4(sum / float(taps * taps), 1.0), position);
}

/// Writes every cell's height in scene units, row by row, for the tour's flight planning.
kernel void cellHeights(texture2d<float, access::read> cells [[texture(0)]],
                        device float *heights [[buffer(0)]],
                        constant GridUniforms &grid [[buffer(1)]],
                        uint2 position [[thread_position_in_grid]]) {
    float3 color = cellColor(cells, position, grid);
    heights[position.y * grid.gridSize.x + position.x] =
        heightValue(color, grid) * grid.heightAmount;
}
