import package::misc;

@group(0) @binding(0) var<storage, read_write> player:vec4u;
@group(0) @binding(1) var<storage, read_write> asteroids:array<vec4u>;
@group(0) @binding(2) var<storage, read_write> chunk_offsets:array<u32>;

@group(1) @binding(0) var<storage, read_write> collision_pair_prefix:array<u32>;

@compute @workgroup_size(256) fn broad_count(
    @builtin(global_invocation_id) global_id:vec3u
) { if (global_id.x >= arrayLength(&asteroids)) { return; }
    var check_count= 0u;

    let this_vector = asteroids[global_id.x];
    let this_chunk = misc::get_chunk(this_vector);

    let player_chunk = misc::get_chunk(player);
    var is_player_in = player_chunk == this_chunk;
    for (var i = 0u; i < 8 || is_player_in; i++) {
        let chunk_coord = misc::idx_to_coord(this_chunk) + misc::offset_vec(i);
        is_player_in = is_player_in || player_chunk == misc::coord_to_idx(chunk_coord);
    }
    check_count += u32(is_player_in);

    for (var i = 0u; i < 4; i++) {
        let chunk_index = misc::coord_to_idx(misc::idx_to_coord(this_chunk) + misc::offset_vec(i));
        let chunk_start = chunk_offsets[chunk_index];
        check_count += chunk_offsets[chunk_index + 1] - chunk_start;
    }

    let this_chunk_start = chunk_offsets[this_chunk];
    check_count += global_id.x - this_chunk_start;
    collision_pair_prefix[global_id.x] = check_count;
}

@compute @workgroup_size(256) fn broad_prefix(
    @builtin(global_invocation_id) global_id:vec3u,
    @builtin(num_subgroups) num_subgroups:u32
) { if (global_id.x > arrayLength(&collision_pair_prefix)) { return; }

    
}