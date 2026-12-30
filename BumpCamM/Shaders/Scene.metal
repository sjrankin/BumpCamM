/// Vertex and fragment shaders for the solid shapes, the wireframes, the shadow map and the
/// unaltered picture.
#include "GridCommon.h"

/// Data passed from the vertex stage to the fragment stage.
struct Surface {
    float4 position [[position]];
    float3 worldPosition;
    float3 normal;
    float3 color;
    float isFill;
};

/// The center of a cell in scene units (z = 0).
static float3 cellCenter(uint2 cell, constant GridUniforms &grid) {
    float2 middle = (float2(grid.gridSize) - 1.0) * 0.5;
    return float3((float(cell.x) - middle.x) * grid.cellSize,
                  (middle.y - float(cell.y)) * grid.cellSize, 0.0);
}

/// Places one solid shape: looks up the cell's color, scales the mesh and lifts it by height.
/// Bars are resized across only, so their length still shows the height.
vertex Surface shapeVertex(uint vertexID [[vertex_id]],
                           uint instanceID [[instance_id]],
                           const device MeshVertex *vertices [[buffer(0)]],
                           constant GridUniforms &grid [[buffer(1)]],
                           constant SceneUniforms &scene [[buffer(2)]],
                           texture2d<float, access::read> cells [[texture(0)]]) {
    uint2 cell = uint2(instanceID % grid.gridSize.x, instanceID / grid.gridSize.x);
    float3 color = cellColor(cells, cell, grid);
    float height = heightValue(color, grid) * grid.heightAmount;
    float3 position = vertices[vertexID].position;
    float3 normal = vertices[vertexID].normal;
    if (grid.huePointer != 0) {
        // Turn clockwise by the hue of the sampled color (0 = up).
        float angle = -rgbToHSV(cells.read(cell).rgb).x * 2.0 * M_PI_F;
        float2x2 turn = float2x2(float2(cos(angle), sin(angle)), float2(-sin(angle), cos(angle)));
        position.xy = turn * position.xy;
        normal.xy = turn * normal.xy;
    }
    float size = grid.cellSize * grid.shapeSize * sizeScale(color, grid);
    if (grid.barMode != 0) {
        float depth = max(height, grid.cellSize * 0.1);
        position.xy *= size;
        position.z = (position.z + 0.5) * depth;
        normal /= float3(size, size, depth);
    } else {
        position *= size;
        position.z += height;
    }
    Surface out;
    out.worldPosition = position + cellCenter(cell, grid);
    out.position = scene.viewProjection * float4(out.worldPosition, 1.0);
    out.normal = normalize(normal);
    out.color = srgbToLinear(color);
    out.isFill = 1.0;
    return out;
}

/// Places one wireframe vertex on its node, shared by the line-only and filled wireframes.
/// Wires in the filled wireframe are lifted a hair so the fill does not swallow them.
vertex Surface wireVertex(uint vertexID [[vertex_id]],
                          uint instanceID [[instance_id]],
                          const device WireVertex *vertices [[buffer(0)]],
                          constant GridUniforms &grid [[buffer(1)]],
                          constant SceneUniforms &scene [[buffer(2)]],
                          constant float &wireLift [[buffer(3)]],
                          texture2d<float, access::read> cells [[texture(0)]]) {
    int2 cell = int2(instanceID % grid.gridSize.x, instanceID / grid.gridSize.x);
    WireVertex input = vertices[vertexID];
    int2 step = int2(int(round(input.offset.x)), -int(round(input.offset.y)));
    int2 node = cell + step;
    // Nodes past the edge collapse onto this one, leaving a zero-size primitive.
    if (node.x >= int(grid.gridSize.x) || node.y >= int(grid.gridSize.y)) {
        node = cell;
        step = int2(0);
    }
    float3 color = cellColor(cells, uint2(node), grid);
    // Slope of the relief at this node, for lighting.
    float dx = (nodeHeight(cells, node + int2(1, 0), grid)
                - nodeHeight(cells, node - int2(1, 0), grid)) / (2.0 * grid.cellSize);
    float dy = (nodeHeight(cells, node - int2(0, 1), grid)
                - nodeHeight(cells, node + int2(0, 1), grid)) / (2.0 * grid.cellSize);
    float3 position = float3(float(step.x), -float(step.y), 0.0) * grid.cellSize;
    position.z = nodeHeight(cells, node, grid)
        + (1.0 - input.isFill) * grid.cellSize * wireLift;
    Surface out;
    out.worldPosition = position + cellCenter(uint2(cell), grid);
    out.position = scene.viewProjection * float4(out.worldPosition, 1.0);
    out.normal = normalize(float3(-dx, -dy, 1.0));
    out.color = srgbToLinear(color);
    out.isFill = input.isFill;
    return out;
}

/// The fraction of the directional light reaching a point (percentage closer filtering).
static float shadowFactor(float3 worldPosition, constant SceneUniforms &scene,
                          depth2d<float> shadowMap) {
    if (scene.shadowsEnabled == 0) { return 1.0; }
    constexpr sampler shadowSampler(coord::normalized, filter::linear,
                                    address::clamp_to_edge, compare_func::less_equal);
    float4 clip = scene.lightViewProjection * float4(worldPosition, 1.0);
    float2 uv = clip.xy * float2(0.5, -0.5) + 0.5;
    float texel = 1.0 / float(shadowMap.get_width());
    float lit = 0.0;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            lit += shadowMap.sample_compare(shadowSampler, uv + float2(x, y) * texel,
                                            clip.z - 0.0015);
        }
    }
    return lit / 9.0;
}

/// Physically based lighting: Burley diffuse and GGX specular from one directional light, plus
/// white ambient light and a reflection of the background color.
static float3 shade(float3 albedo, float metallic, float roughness, float3 worldPosition,
                    float3 normal, constant SceneUniforms &scene, depth2d<float> shadowMap) {
    float3 view = normalize(scene.cameraPosition - worldPosition);
    float3 n = normalize(normal);
    // Shapes are double sided, so always light the side facing the camera.
    if (dot(n, view) < 0.0) { n = -n; }
    float3 light = scene.lightDirection;
    float3 halfway = normalize(view + light);
    float nDotL = saturate(dot(n, light));
    float nDotV = max(dot(n, view), 1.0e-4f);
    float nDotH = saturate(dot(n, halfway));
    float lDotH = saturate(dot(light, halfway));

    float3 f0 = mix(float3(0.04), albedo, metallic);
    float3 diffuseColor = albedo * (1.0 - metallic);

    float f90 = 0.5 + 2.0 * lDotH * lDotH * roughness;
    float viewScatter = 1.0 + (f90 - 1.0) * pow(1.0 - nDotV, 5.0);
    float lightScatter = 1.0 + (f90 - 1.0) * pow(1.0 - nDotL, 5.0);
    float3 diffuse = diffuseColor * viewScatter * lightScatter;

    float alpha = max(roughness * roughness, 0.002f);
    float denominator = nDotH * nDotH * (alpha * alpha - 1.0) + 1.0;
    float distribution = alpha * alpha / (M_PI_F * denominator * denominator);
    float visibility = 0.5 / max(mix(2.0 * nDotL * nDotV, nDotL + nDotV, alpha), 1.0e-5f);
    float3 fresnel = f0 + (saturate(50.0 * f0.g) - f0) * pow(1.0 - lDotH, 5.0);
    float3 specular = distribution * visibility * fresnel * M_PI_F;

    float shadow = shadowFactor(worldPosition, scene, shadowMap);
    float3 direct = (diffuse + specular) * nDotL * scene.lightEnergy * shadow;

    // Analytic approximation of the environment BRDF for the background reflection.
    float4 r = roughness * float4(-1.0, -0.0275, -0.572, 0.022) + float4(1.0, 0.0425, 1.04, -0.04);
    float a004 = min(r.x * r.x, exp2(-9.28 * nDotV)) * r.x + r.y;
    float2 brdf = float2(-1.04, 1.04) * a004 + r.zw;
    float3 ambient = diffuseColor * scene.ambientEnergy
        + scene.backgroundColor * (f0 * brdf.x + brdf.y);

    return direct + ambient;
}

/// Lit surface of a solid shape or of the filled wireframe's cells.
fragment float4 litFragment(Surface in [[stage_in]],
                            constant GridUniforms &grid [[buffer(1)]],
                            constant SceneUniforms &scene [[buffer(2)]],
                            depth2d<float> shadowMap [[texture(1)]]) {
    return float4(shade(in.color, grid.metallic, grid.roughness, in.worldPosition,
                        in.normal, scene, shadowMap), 1.0);
}

/// The dark wires of the filled wireframe: black, with a faint glow of the cell color.
fragment float4 filledWireFragment(Surface in [[stage_in]],
                                   constant SceneUniforms &scene [[buffer(2)]],
                                   depth2d<float> shadowMap [[texture(1)]]) {
    float3 sheen = shade(float3(0.0), 0.0, 1.0, in.worldPosition, in.normal, scene, shadowMap);
    return float4(in.color * 0.35 + sheen, 1.0);
}

/// The unlit lines of the plain wireframe.
fragment float4 unlitFragment(Surface in [[stage_in]]) {
    return float4(in.color, 1.0);
}

/// A corner of the unaltered picture.
struct PictureCorner {
    float4 position [[position]];
    float2 uv;
};

/// One corner of a flat rectangle, drawn as a triangle strip, that faces the screen.
vertex PictureCorner pictureVertex(uint vertexID [[vertex_id]],
                                   constant PictureUniforms &picture [[buffer(0)]]) {
    float2 corner = float2(vertexID & 1, vertexID >> 1);
    PictureCorner out;
    out.position = float4((corner * 2.0 - 1.0) * picture.scale, 0.0, 1.0);
    out.uv = float2(corner.x, 1.0 - corner.y);
    if (picture.flipX != 0) { out.uv.x = 1.0 - out.uv.x; }
    if (picture.flipY != 0) { out.uv.y = 1.0 - out.uv.y; }
    return out;
}

/// The source color as it is. It is made linear only because the view encodes it as sRGB again.
fragment float4 pictureFragment(PictureCorner in [[stage_in]],
                                texture2d<float> source [[texture(0)]]) {
    constexpr sampler pictureSampler(filter::linear, mip_filter::linear, address::clamp_to_edge);
    return float4(srgbToLinear(source.sample(pictureSampler, in.uv).rgb), 1.0);
}
