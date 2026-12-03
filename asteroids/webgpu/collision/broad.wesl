import package::misc;

enable subgroups;

@group(0) @binding(0) var<storage, read_write> debug:u32;

@group(1) @binding(0) var<storage, read_write> player:vec4u;
@group(1) @binding(1) var<storage, read_write> asteroids:array<vec4u>;
@group(1) @binding(2) var<storage, read_write> chunk_offsets:array<u32>;
@group(1) @binding(3) var<storage, read> entity_data:array<u32>;

@group(2) @binding(0) var<storage, read_write> collision_pair_prefix:array<u32>;

@group(3) @binding(0) var<storage, read_write> prefix_global:array<u32>;
@group(3) @binding(1) var<storage, read_write> entity_aabb:array<u32>;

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

var<workgroup> subgroup_totals:array<u32, 16>;

@compute @workgroup_size(256) fn broad_prefix_count(
    @builtin(workgroup_id) workgroup_id:vec3u,
    @builtin(subgroup_id) subgroup_id:u32,
    @builtin(subgroup_invocation_id) sub_id:u32,
    @builtin(subgroup_size) subgroup_size:u32,
    @builtin(num_subgroups) num_subgroups:u32
) {
    let start_index = workgroup_id.x * 256 * 16 + subgroup_id * subgroup_size * 16;
    if (start_index >= arrayLength(&collision_pair_prefix)) { return; }

    let leader_id = subgroup_size - 1;
    var total = 0u;
    for (var i = 0u; i < 16; i++) {
        let index = start_index + sub_id + i * subgroup_size;
        let this_count = collision_pair_prefix[index];

        let this_prefix = subgroupExclusiveAdd(this_count) + total;
        if (sub_id == leader_id) {
            total = this_prefix + this_count;
        }
        total = subgroupShuffle(total, leader_id);
    }

    if (subgroupElect()) {subgroup_totals[subgroup_id] = total;}
    workgroupBarrier();

    if (subgroup_id != 0) { return; }

    var workgroup_total:u32;
    workgroup_total = subgroupAdd(select(0u,subgroup_totals[sub_id], sub_id < num_subgroups));
    if (subgroupElect()) { prefix_global[workgroup_id.x] = workgroup_total; }
}

@compute @workgroup_size(256) fn broad_prefix_global(
    @builtin(workgroup_id) workgroup_id:vec3u,
    @builtin(subgroup_id) subgroup_id:u32,
    @builtin(subgroup_invocation_id) sub_id:u32,
    @builtin(subgroup_size) subgroup_size:u32,
    @builtin(num_subgroups) num_subgroups:u32
) {
    let start_index = subgroup_id * subgroup_size * 16;
    if (start_index >= arrayLength(&prefix_global)) { return; }

    var this_offsets:array<u32, 16>;

    let leader_id = subgroup_size - 1;
    var total = 0u;
    for (var i = 0u; i < 16; i++) {
        let index = start_index + sub_id + i * subgroup_size;
        let this_count = prefix_global[index];

        let this_prefix = subgroupExclusiveAdd(this_count) + total;
        this_offsets[i] = this_prefix;
        if (sub_id == leader_id) { total = this_prefix + this_count; }
        total = subgroupShuffle(total, leader_id);
    }

    if (subgroupElect()) { subgroup_totals[subgroup_id] = total; }
    workgroupBarrier();

    let subgroup_offset =  subgroupAdd(select(0u, subgroup_totals[sub_id], sub_id < subgroup_id));
    for (var i = 0u; i < 16u; i++) {
        prefix_global[start_index + sub_id + i * subgroup_size] = subgroup_offset + this_offsets[i];
    }
}

@compute @workgroup(256) fn broad_prefix(
    @builtin(workgroup_id) workgroup_id:vec3u,
    @builtin(subgroup_id) subgroup_id:u32,
    @builtin(subgroup_invocation_id) sub_id:u32,
    @builtin(subgroup_size) subgroup_size:u32,
    @builtin(num_subgroups) num_subgroups:u32
) {
    let start_index = workgroup_id.x * 256 * 16 + subgroup_id * subgroup_size * 16;
    if (start_index >= arrayLength(&collision_pair_prefix)) { return; }

    var this_offsets:array<u32, 16>;

    let leader_id = subgroup_size - 1;
    var total = 0u;
    for (var i = 0u; i < 16; i++) {
        let index = start_index + sub_id + i * subgroup_size;
        let this_count = collision_pair_prefix[index];

        let this_prefix = subgroupExclusiveAdd(this_count) + total;
        if (sub_id == leader_id) { total = this_prefix + total; }
        total = subgroupShuffle(total, leader_id);
    }

    if (subgroupElect()) { subgroup_totals[subgroup_id] = total; }
    workgroupBarrier();

    let subgroup_offset = subgroupAdd(select(0u, subgroup_totals[sub_id], sub_id < subgroup_id));
    let global_offset = prefix_global[workgroup_id.x];
    for (var i = 0u; i < 16; i++) {
        collision_pair_prefix[start_index + sub_id + i * subgroup_size] = global_offset + subgroup_offset + this_offsets[i];
    }
}

@compute @workgroup(256) fn broad_load(
    @builtin(global_invocation_id) global_id:vec3u
) { if (global_id.x >= arrayLength(&asteroids)) { return; }

    let this_vector = asteroids[global_id.x];
    let this_chunk = misc::get_chunk(this_vector);

    let player_chunk = misc::get_chunk(player);
    var is_player_in = player_chunk == this_chunk;
    for (var i = 0u; i < 8 || is_player_in; i++) {
        let chunk_coord = misc::idx_to_coord(this_chunk) + misc::offset_vec(i);
        is_player_in = is_player_in || player_chunk == misc::coord_to_idx(chunk_coord);
    }

    for (var i = 0u; i < 4; i++) {
        let chunk_index = misc::coord_to_idx(misc::idx_to_coord(this_chunk) + misc::offset_vec(i));
        let chunk_start = chunk_offsets[chunk_index];
    }


}