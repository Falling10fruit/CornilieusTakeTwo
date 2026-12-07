import package::misc;

enable subgroups;

@group(0) @binding(0) var<storage, read_write> debug:u32;

@group(1) @binding(0) var<storage, read_write> player:vec4u;
@group(1) @binding(1) var<storage, read_write> asteroids:array<vec4u>;
@group(1) @binding(2) var<storage, read_write> chunk_offsets:array<u32>;
@group(1) @binding(3) var<storage, read> entity_data:array<u32>;

@group(2) @binding(0) var<storage, read_write> collision_pair_prefix:array<u32>;
@group(2) @binding(1) var<storage, read_write> collision_pair_indicies:array<vec2u>;

struct Bound {
    entity_id:u32,
    entity_type:u32,
    id:u32,
    rot:f32,
    nodes_count:u32,
    nodes:array<u32, 16>
}
fn get_bound_info(collider_info:u32) -> Bound {
    let entity_id = collider_info & 0xFFFFFFFFFu;
    let entity_vec = asteroids[entity_id];
    let entity_type = entity_vec.w & 0xFFu;
    let entity_rot_rad = (f32(entity_vec.z >> 16) / f32(1u << 16)) * 2 * 3.1415926535;

    let bound_id = collider_info >> 24;

    var nodes_array:array<u32, 16>;
    let nodes_count = load_nodes(entity_type, bound_id, &nodes_array);
    
    return Bound(
        entity_id,
        entity_type,
        bound_id,
        entity_rot_rad,
        nodes_count,
        nodes_array
    );
}

fn load_nodes(entity_type:u32, bound_id:u32, nodes_array:ptr<function, array<u32, 16>>) -> u32 { // returns nodes_count
    let entity_bounds_info = entity_data[entity_type];
    let first_bound_idx = entity_bounds_info >> 4;
    let bounds_count = entity_bounds_info & 0xFu;

    let bound_info = entity_data[first_bound_idx + bound_id];
    let first_node_idx_offset = bound_info >> 4;

    let node_count = bound_info & 0xFu;
    for (var node_id = 0u; node_id < node_count; node_id++) {
        let node_info = entity_data[first_bound_idx + bound_id + bounds_count + first_node_idx_offset + node_id];
        (*nodes_array)[node_id] = node_info;
    }
    return node_count;
}

@compute @workgroup(256) fn gjk_time(
    @builtin(global_invocation_id) global_id:vec3u
) { if (global_id.x >= arrayLength(&asteroids)) { return; }
    let pair_info = collision_pair_indicies[global_id.x];
    let bound_0 = get_bound_info(pair_info.x);
    let bound_1 = get_bound_info(pair_info.y);

    let ran_norm = f32(misc::pcg_hash(global_id.x) >> 1)/f32(1u << 31);
    let ran_dir = ran_norm * 2 * 3.1415926535;

}

fn support(dir_rad:f32, bound:Bound) -> u32 {
    let dir_vec = vec2f(cos(dir_rad), sin(dir_rad));

    var point_idx = 0u;
    let this_dot = dot(dir_vec, unpack2x16float(bound.nodes[point_idx]));
    
    point_idx = shift_idx(point_idx, bound.nodes_count, 1);
    let ascend_dot = dot(dir_vec, unpack2x16float(bound.nodes[point_idx]));

    point_idx = shift_idx(point_idx, bound.nodes_count, -2);
    let descend_dot = dot(dir_vec, unpack2x16float(bound.nodes[point_idx]));

    var slope = 0;
    if (ascend_dot > this_dot) {
        slope = 1;
        point_idx = shift_idx(point_idx, bound.nodes_count, 2);
    } else if (descend_dot > this_dot) {
        slope = -1;
    } else { return 0; } 
    
    var curr_dot = dot(dir_vec, unpack2x16float(bound.nodes[point_idx]));
    for (var i = 1u; i < bound.nodes_count/2; i++) {
        point_idx = shift_idx(point_idx, bound.nodes_count, slope);
        let new_dot = dot(dir_vec, unpack2x16float(bound.nodes[point_idx]));

        if (new_dot < curr_dot) { break; }
        curr_dot = new_dot;
    }
    return point_idx;
}

fn shift_idx(curr_index:u32, size:u32, shift:i32) -> u32 {
    let i_size = i32(size);
    let shifted = (i32(curr_index) + shift) % i_size;
    return u32((shifted + i_size) % i_size);
}

fn get_translated_node()