const epsilon = 1e-12; // cluade recommended this magic number
override WORLD_CHUNK_WIDTH:u32 = 400;
override WORLD_CHUNK_HEIGHT:u32 = 400;

// status   |           chunk
// 01010101 | 01010101 01010101 01010101 (x)
// y vel    x vel    y pos    x pos     idk in pixels ig :) super speed
// 01010101 01010101 01010101 01010101 (y)
// rotation vel      rotation
// 01010101 01010101 01010101 01010101 (z)
//          parent id         | entity type
// 01010101 01010101 01010101 | 01010101 (w)

// status bits:
// player only: [recoil cycle] [health left    |     dies
//                     01           01      01 |  0   1

fn set_vec(
    vec:vec4u, id:u32,
    player:ptr<storage, vec4u, read_write>,
    entities:ptr<storage, array<vec4u>, read_write>
) {
    if (id == 0xFFFFFFu) { *player = vec; }
    else { (*entities)[id] = vec; }
}

fn check_dead(vec:vec4u) -> bool { return ((vec.x >> 24) & 1u) == 1u; }
fn get_chunk(vec:vec4u) -> u32 { return vec.x & 0xFFFFFFu; }
fn get_type(vec:vec4u) -> u32 { return vec.z & 0xFFu; }
fn set_type(vec:ptr<function, vec4u>, entity_type:u32) {
    (*vec).z &= ~0xFFu;
    (*vec).z += entity_type;
}
fn get_pos(vec:vec4u) -> vec2u {
    let chunk = get_chunk(vec);
    let chunk_x = chunk / WORLD_CHUNK_WIDTH;
    let chunk_y = chunk % WORLD_CHUNK_WIDTH;
    let pos = unpack4xU8(vec.y).xy;

    return vec2u(
        pos.x + (chunk_x << 8),
        pos.y + (chunk_y << 8)
    );
}
fn set_pos(vec:ptr<function, vec4u>, pos:vec2u) {
    (*vec).y &= ~0xFFFFu;
    (*vec).y += pack4xU8(vec4u(pos.x, pos.y, 0u, 0u));
}
fn get_vel(vec:vec4u) -> vec2i { return unpack4xI8(vec.y).zw; }
fn set_vel(vec:ptr<function, vec4u>, vel:vec2u) {
    (*vec).y &= 0xFFFF0000u;
    (*vec).y += (vel.x << 8) + vel.y;
}
fn get_rot(vec:vec4u) -> f32 { return (f32(vec.z >> 16) / f32(1u << 16)) * 2 * 3.1415926535; }
fn set_rot(vec:ptr<function, vec4u>, rot:f32) {
    let rot_norm = rot / (2 * 3.1415926535);
    let rot_raw = u32(rot_norm * f32(1u << 16));
    (*vec).z &= 0x0000FFFFu;
    (*vec).z += rot_raw << 16;
}
fn get_rot_vel(vec:vec4u) -> f32 { return unpack2x16float(vec.z).y; }
fn set_rot_vel(vec:ptr<function, vec4u>, rot_vel:f32) {
    (*vec).z &= 0xFFFF0000u;
    (*vec).z += pack2x16float(vec2f(0.0, rot_vel));
}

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
// [collision check]     [this bound id]  | this id
// 0                 101 0101             | 01010101 01010101 01010101 (x)
// idk bro but each      [other bound id] | other id
// can only have 16 0101 0101             | 01010101 01010101 01010101 (y)
// bounds anyways so it doesn't matter if one has 8 while the other only has 7 bits
fn cross2d(a: vec2f, b: vec2f) -> f32 { return a.x * b.y - a.y * b.x; }
fn cross2d_vec_scalar(a: vec2f, b: f32) -> vec2f { return vec2f(b * a.y, -b * a.x); }
fn perp_vec(base:vec2f, dir:vec2f) -> vec2f { return cross2d_vec_scalar(base,cross2d(base, dir)); }

struct Bound {
    entity_id:u32,
    entity_type:u32,
    id:u32,
    rot:f32,
    nodes_count:u32,
    nodes:array<u32, 16>
}
fn get_bound_info(
    collider_info:u32,
    entities:ptr<storage, array<vec4u>, read_write>,
    entity_data:ptr<storage, array<u32>>
) -> Bound {
    let entity_id = collider_info & 0x00FFFFFFFFFu;
    let entity_vec = (*entities)[entity_id];
    let entity_type = get_type(entity_vec);
    let entity_rot_rad = get_rot(entity_vec);

    let bound_id = (collider_info >> 24) & 0xFu;

    var nodes_array:array<u32, 16>;
    let nodes_count = load_nodes(entity_type, bound_id, &nodes_array, entity_data);

    return Bound(
        entity_id,
        entity_type,
        bound_id,
        entity_rot_rad,
        nodes_count,
        nodes_array
    );
}
fn load_nodes(
    entity_type:u32,
    bound_id:u32,
    nodes_array:ptr<function, array<u32, 16>>,
    entity_data:ptr<storage, array<u32>>
) -> u32 { // returns nodes_count
    let entity_bounds_info = (*entity_data)[entity_type];
    let first_bound_idx = entity_bounds_info >> 4;
    let bounds_count = entity_bounds_info & 0xFu;

    let bound_info = (*entity_data)[first_bound_idx + bound_id];
    let first_node_idx_offset = bound_info >> 4;

    let node_count = bound_info & 0xFu;
    for (var node_id = 0u; node_id < node_count; node_id++) {
        let node_info = (*entity_data)[first_bound_idx + bound_id + bounds_count + first_node_idx_offset + node_id];
        (*nodes_array)[node_id] = node_info;
    }
    return node_count;
}

fn edge_dist(edge_vec:vec2f, point:vec2f) -> f32 { return dot(edge_vec, point)/length(edge_vec); }

fn createTranslateMatrix(translate_vector: vec2f) -> mat3x3f {
    return mat3x3(                                   // ╭                ╮
        1.0,  0.0,  0.0,                             // | 1.0  0.0  xPos |
        0.0,  1.0,  0.0,                             // | 0.0  1.0  yPos |
        translate_vector.x, translate_vector.y, 1.0, // | 0.0  0.0  1.0  |
    );                                               // ╰                ╯
}

fn createRotateMatrix(rotation : f32) -> mat3x3f {
    return mat3x3(
         cos(rotation), sin(rotation), 0.0,
        -sin(rotation), cos(rotation), 0.0,
         0.0,     0.0,     1.0,
    );
}

fn createScaleMatrix(scale : vec2f) -> mat3x3f {
    return mat3x3f(            // ╭       ╮
        scale.x, 0.0,     0.0, // | x 0 0 |
        0.0,     scale.y, 0.0, // | 0 y 0 |
        0.0,     0.0,     1.0, // | 0 0 1 |
    );                         // ╰       ╯
}
