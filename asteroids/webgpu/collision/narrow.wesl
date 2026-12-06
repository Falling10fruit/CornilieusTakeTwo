import package::misc;

enable subgroups;

@group(0) @binding(0) var<storage, read_write> debug:u32;

@group(1) @binding(0) var<storage, read_write> player:vec4u;
@group(1) @binding(1) var<storage, read_write> asteroids:array<vec4u>;
@group(1) @binding(2) var<storage, read_write> chunk_offsets:array<u32>;
@group(1) @binding(3) var<storage, read> entity_data:array<u32>;

@group(2) @binding(0) var<storage, read_write> collision_pair_prefix:array<u32>;
@group(2) @binding(1) var<storage, read_write> collision_pair_indicies:array<vec2u>;

var<private> this_id:u32; // and a couple bits at the front to keep the nodes amount
var<private> other_id:u32;
var<private> nodes_0:array<u32, 16>;
var<private> nodes_1:array<u32, 16>;
fn load_nodes(entity_type:u32, bound_id:u32, nodes_array:ptr<private, array<u32, 16>>) -> u32 { // returns nodes_count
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

fn load_pair_info(pair_info:vec2u) {
    this_id = pair_info.x;
    other_id = pair_info.y & 0xFFFFFFu;
    
    let this_type = misc::get_type(asteroids[this_id]);
    let this_bound_id = (pair_info.y >> 24) & 0xFu;
    this_id += load_nodes(this_type, this_bound_id, &nodes_0) << 24;
    
    var this_type = select(0u, misc::get_type(asteroids[other_id]), other_id == 0xFFFFFFu);
    var this_bound_id = (pair_info.y >> 24) & 0xFu;
    other_id += load_nodes(this_type, this_bound_id, &nodes_0) << 24;
}

@compute @workgroup(256) fn gjk_time(
    @builtin(global_invocation_id) global_id:vec3u
) { if (global_id.x >= arrayLength(&asteroids)) { return; }
    load_pair_info(collision_pair_indicies[global_id.x]);

    let ran_norm = f32(misc::pcg_hash(global_id.x) >> 1)/f32(1u << 31);
    let ran_dir = ran_norm * 2 * 3.1415926535;

}

fn support(dir_rad:f32, points:ptr<private, array<u32, 16>>, points_count:u32) -> u32 {
    let dir_vec = vec2f(cos(dir_rad), sin(dir_rad));

    var point_idx = 0u;
    let this_dot = dot(dir_vec, unpack2x16float(points[point_idx]));
    
    point_idx = shift_idx(point_idx, points_count, 1);
    let ascend_dot = dot(dir_vec, unpack2x16float(points[point_idx]));

    point_idx = shift_idx(point_idx, points_count, -2);
    let descend_dot = dot(dir_vec, unpack2x16float(points[point_idx]));

    var slope = 0;
    if (ascend_dot > this_dot) {
        slope = 1;
        point_idx = shift_idx(point_idx, points_count, 2);
    } else if (descend_dot > this_dot) {
        slope = -1;
    } else { return 0; } 
    
    var curr_dot = dot(dir_vec, unpack2x16float(points[point_idx]));
    for (var i = 1u; i < points_count/2; i++) {
        point_idx = shift_idx(point_idx, points_count, slope);
        let new_dot = dot(dir_vec, unpack2x16float(points[point_idx]));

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