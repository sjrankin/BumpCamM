/// Types shared between Swift (through the bridging header) and the Metal shaders.
#ifndef ShaderTypes_h
#define ShaderTypes_h

#include <simd/simd.h>

/// One vertex of a solid shape mesh, in the unit cell.
typedef struct {
    simd_float3 position;
    simd_float3 normal;
} MeshVertex;

/// One vertex of the wireframe meshes. `offset` names the neighbor node the vertex belongs to
/// (x = columns to the right, y = rows down, negated).
typedef struct {
    simd_float2 offset;
    float isFill;
} WireVertex;

/// Values describing the grid and how each cell becomes a shape.
typedef struct {
    simd_uint2 gridSize;
    float cellSize;
    float heightAmount;
    int heightMode;
    int heightInvert;
    int colorMode;
    float levels;
    float shapeSize;
    int sizeMode;
    int sizeEnlarge;
    int huePointer;
    int barMode;
    float metallic;
    float roughness;
} GridUniforms;

/// Camera and lighting values for one frame.
typedef struct {
    simd_float4x4 viewProjection;
    simd_float4x4 lightViewProjection;
    simd_float3 cameraPosition;
    simd_float3 lightDirection;
    simd_float3 backgroundColor;
    float lightEnergy;
    float ambientEnergy;
    int shadowsEnabled;
} SceneUniforms;

/// Values for drawing the unaltered picture. `scale` fits its shape inside the view.
typedef struct {
    simd_float2 scale;
    int flipX;
    int flipY;
} PictureUniforms;

/// Values for the pass that reduces the source image to one pixel per cell.
typedef struct {
    simd_float2 sourceSize;
    simd_float2 gridSize;
    int flipX;
    int flipY;
    int hasMipmaps;
} PixellateUniforms;

#endif
