override WORLD_CHUNK_WIDTH:u32 = 400;
override WORLD_CHUNK_HEIGHT:u32 = 400;

// status   |           chunk
// 01010101 | 01010101 01010101 01010101 (x)
//   x pos   y pos    x vel    y vel
// 01010101 01010101 01010101 01010101 (y)
//      rotation       rotation vel
// 01010101 01010101 01010101 01010101 (z)
//              parent id
// 01010101 01010101 01010101 01010101 (w)

// status bits:
// player only:         health left | dies
//               01010       10     | 

fn get_chunk(vec:vec4u) -> u32 { return vec.x & 0xFFFFFFu; } 

var<private> surround_offsets:u32 = 0xA9864210u;
fn offset_vec(i:u32) -> vec2i {
    let window = (surround_offsets >> (i * 4)) & 0xFu;
    let x = bitcast<i32>(window & 3u) - 1;
    let y = bitcast<i32>((window >> 2) & 3u) - 1;
    return vec2i(x, y);
}

fn idx_to_coord(idx:u32) -> vec2i { return vec2i(i32(idx % WORLD_CHUNK_WIDTH), i32(idx / WORLD_CHUNK_WIDTH)); }
fn coord_to_idx(coord:vec2i) -> u32 { return u32(coord.x) + u32(coord.y) * WORLD_CHUNK_WIDTH; }