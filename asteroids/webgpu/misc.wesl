override WORLD_CHUNK_WIDTH:u32 = 400;
override WORLD_CHUNK_HEIGHT:u32 = 400;

// status   |           chunk
// 01010101 | 01010101 01010101 01010101 (x)
//   x pos   y pos    x vel    y vel
// 01010101 01010101 01010101 01010101 (y)
//      rotation       rotation vel
// 01010101 01010101 01010101 01010101 (z)
//          parent id         | entity type
// 01010101 01010101 01010101 | 01010101 (w)

// status bits:
// player only: [recoil cycle] [health left    |     dies
//                     01           01      01 |  0   1

fn get_chunk(vec:vec4u) -> u32 { return vec.x & 0xFFFFFFu; }
fn get_type(vec:vec4u) -> u32 { return vec.z & 0xFFu; }

var<private> surround_offsets:u32 = 0xA9864210u;
fn offset_vec(i:u32) -> vec2i {
    let window = (surround_offsets >> (i * 4)) & 0xFu;
    let x = bitcast<i32>(window & 3u) - 1;
    let y = bitcast<i32>((window >> 2) & 3u) - 1;
    return vec2i(x, y);
}

fn idx_to_coord(idx:u32) -> vec2i { return vec2i(i32(idx % WORLD_CHUNK_WIDTH), i32(idx / WORLD_CHUNK_WIDTH)); }
fn coord_to_idx(coord:vec2i) -> u32 { return u32(coord.x) + u32(coord.y) * WORLD_CHUNK_WIDTH; }

// first bound index               | bounds count
// 01010101 01010101 01010101 0101 | 0101 (entity_data)
// first node idx from last bound  | node count
// 01010101 01010101 01010101 0101 | 0101 (bound data)
// x_pos (f16)      y_pos (f16)
// 0101010101010101 0101010101010101 (node data)

fn get_bounds_count(entity_data: ptr<storage, array<u32>>, vec: vec4u) -> u32 { return get_bounds_count_from_entity_data(entity_data[get_type(vec)]); }
fn get_bounds_count_from_entity_data(data:u32) -> u32 { return data & 0xFu; }

// https://www.reedbeta.com/blog/hash-functions-for-gpu-rendering/
fn pcg_hash(input:u32) -> u32 {
    let state = input * 747796405u + 2891336453u;
    let word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
    return (word >> 22u) ^ word;
}

// collision pair info diagram
// [collision check] [this bound id] | this id
// 0                 1010101         | 01010101 01010101 01010101 (x)
//                  [other bound id] | other id
//                  01010101         | 01010101 01010101 01010101 (y)

fn cross2d(a: vec2f, b: vec2f) -> f32 { return a.x * b.y - a.y * b.x; }
fn cross2d_vec_scalar(a: vec2f, b: f32) -> vec2f { return vec2f(b * a.y, -b * a.x); }
fn perp_vec(base:vec2f, dir:vec2f) -> vec2f { return cross2d_vec_scalar(base,cross2d(base, dir)); }


fn edge_dist(edge_vec:vec2f, point:vec2f) -> f32 { return dot(edge_vec, point)/length(edge_vec); }