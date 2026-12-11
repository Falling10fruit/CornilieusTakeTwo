import super::vertex::VertexOutput;

//   0  ,  0                  width  ,    0
//
//                viewport
//
//  0 , height               width, height

@group(0) @binding(0) var<uniform> viewport : vec2f;
@group(0) @binding(1) var<storage, read_write> buffer_to_render : array<array<u32, 16>>; // change buffer type

@fragment fn fragment(vertex_output: VertexOutput) -> @location(0) vec4f {
}
