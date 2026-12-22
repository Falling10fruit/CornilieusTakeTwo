import package::misc;

enable subgroups;

@group(0) @binding(0) var<storage, read_write> debug:u32;

@group(1) @binding(0) var<storage, read_write> player:vec4u;
@group(1) @binding(1) var<storage, read_write> entity_count:atomic<u32>;
@group(1) @binding(2) var<storage, read_write> entities:array<vec4u>;
@group(1) @binding(3) var<storage, read_write> chunk_offsets:array<u32>;
@group(1) @binding(4) var<storage, read> entity_data:array<u32>;

@group(2) @binding(0) var<storage, read_write> collision_pair_count:u32;
@group(2) @binding(1) var<storage, read_write> collision_pair_prefix:array<u32>;
@group(2) @binding(2) var<storage, read_write> collision_pair_indicies:array<vec2u>;

var<private> other_pos_count = 0.0;
var<private> avg_other_pos = vec2f(0.0, 0.0);
// idk what it looks like im based off vibes
fn update_avg(pos:vec2f) {
    avg_other_pos = ((avg_other_pos * other_pos_count) + pos)/(other_pos_count + 1.0);
    other_pos_count += 1.0;
}

@compute @workgroup_size(256) fn collide(
    @builtin(global_invocation_id) global_id:vec3u
) { if (global_id.x >= arrayLength(&collision_pair_prefix)) { return; }

    var index = collision_pair_prefix[global_id.x];
    let indicies_end_idx = select(
        collision_pair_prefix[global_id.x + 1],
        collision_pair_count,
        global_id.x == arrayLength(&collision_pair_prefix) - 1
    );

    let this_bound = misc::get_bound_info(
        collision_pair_indicies[index][0],
        &entities, &entity_data
    );
    let this_bounds_count = misc::get_bounds_count_from_entity_data(entity_data[this_bound.entity_type]);
    var this_vec = entities[this_bound.entity_id];
    let this_pos = vec2f(misc::get_pos(this_vec));

    while (index < indicies_end_idx) {
        let other_bound = misc::get_bound_info(
            collision_pair_indicies[index][1],
            &entities, &entity_data
        );
        let other_bounds_count = misc::get_bounds_count_from_entity_data(entity_data[other_bound.entity_type]);
        var other_vec = select(
            entities[other_bound.entity_id], player,
            other_bound.entity_id == 0xFFFFFFu
        );
        let other_pos = vec2f(misc::get_pos(other_vec));
        let other_vel = vec2f(misc::get_vel(other_vec));

        let norm = vec2f(other_pos - this_pos);
        let vel_reflected = other_vel + 2 * reflection_bump(other_vel, norm);
        misc::set_vel(&other_vec, vec2u(vel_reflected));
        misc::set_vec(
            other_vec, index,
            &player, &entities
        );

        update_avg(other_pos);
        index += this_bounds_count * other_bounds_count;
    }

    let this_vel = vec2f(misc::get_vel(this_vec));
    let norm = vec2f(this_pos - avg_other_pos);
    let vel_reflected = this_vel + 2 * reflection_bump(this_vel, norm);
    misc::set_vel(&this_vec, vec2u(vel_reflected));
    entities[this_bound.entity_id] = this_vec;
}

// https://www.geogebra.org/calculator/e3xr7tuy
fn reflection_bump(vel:vec2f, normal:vec2f) -> vec2f {
    let numerator = dot(vel, normal);
    if (numerator < 0.0) { return vec2f(0.0, 0.0); }

    return numerator * normal / dot(normal, normal);
}