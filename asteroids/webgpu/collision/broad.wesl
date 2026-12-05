import package::misc;

enable subgroups;

@group(0) @binding(0) var<storage, read_write> debug:u32;

@group(1) @binding(0) var<storage, read_write> player:vec4u;
@group(1) @binding(1) var<storage, read_write> asteroids:array<vec4u>;
@group(1) @binding(2) var<storage, read_write> chunk_offsets:array<u32>;
@group(1) @binding(3) var<storage, read> entity_data:array<u32>;

@group(2) @binding(0) var<storage, read_write> collision_pair_prefix:array<u32>;
@group(2) @binding(1) var<storage, read_write> collision_pair_indicies:array<u32>; // 0xFFFFFFFFu means player (so change it when you make player be part of entities)

@group(3) @binding(0) var<storage, read_write> prefix_global:array<u32>;
@group(3) @binding(1) var<storage, read> entity_widths:array<u32>;

fn check_broad(incident:vec4u, exterior:vec4u) -> bool {
    let incident_width = entity_widths[misc::get_id(incident)];
    let exterior_width = entity_widths[misc::get_id(exterior)];
    return f32(incident_width + exterior_width) > get_pos_diff_sqrd(incident, exterior);
}

fn get_dist_sqrd(vec:vec2f) -> f32 { return vec.x * vec.x + vec.y * vec.y; }
fn get_pos_diff_sqrd(incident:vec4u, exterior:vec4u) -> f32 {
    let incident_chunk = misc::get_chunk(incident);
    let exterior_chunk = misc::get_chunk(exterior);
    let incident_chunk_pos = misc::idx_to_coord(incident_chunk);
    let exterior_chunk_pos = misc::idx_to_coord(exterior_chunk);
    let chunk_offset = exterior_chunk_pos - incident_chunk_pos;

    let incident_pos = vec2i(unpack4xU8(incident.y).xy);
    let exterior_pos = vec2i(unpack4xU8(exterior.y).xy);
    let pos_offset = exterior_pos - incident_pos;

    let dist_sqrd_vec = vec2f(incident_pos + chunk_offset);
    return get_dist_sqrd(dist_sqrd_vec);
}

@compute @workgroup_size(256) fn broad_count(
    @builtin(global_invocation_id) global_id:vec3u
) { if (global_id.x >= arrayLength(&asteroids)) { return; }

    let this_vector = asteroids[global_id.x];
    let this_chunk = misc::get_chunk(this_vector);

    var check_count = u32(check_broad(this_vector, player));
    for (var i = 0u; i < 4; i++) {
        let chunk_index = misc::coord_to_idx(misc::idx_to_coord(this_chunk) + misc::offset_vec(i));
        
        let chunk_start = chunk_offsets[chunk_index];
        let chunk_end = chunk_offsets[chunk_index + 1];
        for (var index = chunk_start; index < chunk_end; index++) {
            let other_vec = asteroids[index];
            check_count += u32(check_broad(this_vector, other_vec));
        }
    }

    for (var index = chunk_offsets[this_chunk]; index < global_id.x; index++) {
        let other_vec = asteroids[index];
        check_count += u32(check_broad(this_vector, other_vec));
    }
                         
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

var<private> rolling_index:u32;
@compute @workgroup(256) fn broad_load(
    @builtin(global_invocation_id) global_id:vec3u
) { if (global_id.x >= arrayLength(&asteroids)) { return; }
    rolling_index = collision_pair_prefix[global_id.x];

    let this_vector = asteroids[global_id.x];
    let this_chunk = misc::get_chunk(this_vector);

    if (check_broad(this_vector, player)) { load_collision_pair_index(0xFFFFFFFFu); }
    
    for (var i = 0u; i < 4; i++) {
        let chunk_index = misc::coord_to_idx(misc::idx_to_coord(this_chunk) + misc::offset_vec(i));
        
        let chunk_start = chunk_offsets[chunk_index];
        let chunk_end = chunk_offsets[chunk_index + 1];
        for (var index = chunk_start; index < chunk_end; index++) {
            let other_vec = asteroids[index];
            if (check_broad(this_vector, other_vec)) { load_collision_pair_index(index); }
        }
    }

    for (var index = chunk_offsets[this_chunk]; index < global_id.x; index++) {
        let other_vec = asteroids[index];
        if (check_broad(this_vector, other_vec)) { load_collision_pair_index(index); }
    }
}

fn load_collision_pair_index(new_index:u32) { collision_pair_indicies[rolling_index] = new_index; rolling_index++; }