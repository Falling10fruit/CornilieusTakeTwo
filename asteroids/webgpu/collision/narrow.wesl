import package::misc;

enable subgroups;

@group(0) @binding(0) var<storage, read_write> debug:u32;

@group(1) @binding(0) var<storage, read_write> player:vec4u;
@group(1) @binding(1) var<storage, read_write> asteroids:array<vec4u>;
@group(1) @binding(2) var<storage, read_write> chunk_offsets:array<u32>;
@group(1) @binding(3) var<storage, read> entity_data:array<u32>;

@group(2) @binding(0) var<storage, read_write> collision_pair_prefix:array<u32>;
@group(2) @binding(1) var<storage, read_write> collision_pair_indicies:array<u32>;

var<private> nodes_0:array<u32, 16>;
var<private> nodes_1:array<u32, 16>;
fn load_nodes(entity_type:u32, nodes_array:ptr<private, array<u32, 16>>) {
    let entity_bounds_info = entity_data[entity_type];
    let first_bound_idx = entity_bounds_info >> 4;

    let bounds_count = entity_bounds_info & 0xFu;
    for (var bound_id  = 0u; bound_id < bounds_count; bound_id++) {
        let bound_info = entity_data[first_bound_idx + bound_id];
        let first_node_idx_offset = bound_info >> 4;

        let node_count = bound_info & 0xFu;
        for (var node_id = 0u; node_id < node_count; node_id++) {
            let node_info = entity_data[first_bound_idx + bound_id + bounds_count + first_node_idx_offset + node_id];
            (*nodes_array)[node_id] = node_info;
        }
    }
}

@compute @workgroup(256) fn gjk_time(
    @builtin(global_invocation_id) global_id:vec3u
) { if (global_id.x >= arrayLength(&asteroids)) { return; }

    load_nodes()

    let ran_dir = misc::pcg_hash(global_id.x) & 0xFFFFu;

}

fn support(entity_id:u32, dir:u32) -> u32 {
    for 
}

