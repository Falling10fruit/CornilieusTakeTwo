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
// player only:     recoil cycle   health left | dies
//               010    10              10     |  1

fn get_chunk(vec:vec4u) -> u32 { return vec.x & 0xFFFFFFu; }
fn get_id(vec:vec4u) -> u32 { return vec.z & 0xFFu; }

var<private> surround_offsets:u32 = 0xA9864210u;
fn offset_vec(i:u32) -> vec2i {
    let window = (surround_offsets >> (i * 4)) & 0xFu;
    let x = bitcast<i32>(window & 3u) - 1;
    let y = bitcast<i32>((window >> 2) & 3u) - 1;
    return vec2i(x, y);
}

fn idx_to_coord(idx:u32) -> vec2i { return vec2i(i32(idx % WORLD_CHUNK_WIDTH), i32(idx / WORLD_CHUNK_WIDTH)); }
fn coord_to_idx(coord:vec2i) -> u32 { return u32(coord.x) + u32(coord.y) * WORLD_CHUNK_WIDTH; }

//     first bound index      | bounds count
// 01010101 01010101 01010101 |   01010101 (entity_data)
// first node idx from last bound | node count
// 01010101 01010101 01010101     | 01010101 (bound data)
//   s_pos (f16)       y_pos (f16)
// 0101010101010101 0101010101010101 (node data)

fn soething(entity_data: ptr<storage, array<u32>>, entity_type_idx:u32) {
    let entity_bounds_info = entity_data[entity_type_idx];
    let first_bound_idx = entity_bounds_info >> 8;

    let bounds_count = entity_bounds_info & 0xFFu;
    for (var bound_id  = 0u; bound_id < bounds_count; bound_id++) {
        let bound_info = entity_data[first_bound_idx + bound_id];
        let first_node_idx_offset = bound_info >> 8;

        let node_count = bound_info & 0xFFu;
        for (var node_id = 0u; node_id < node_count; node_id++) {
            let node_info = entity_data[first_bound_idx + bound_id + bounds_count + first_node_idx_offset + node_id];
            let pos = unpack2x16float(node_info);
        }
    }
}