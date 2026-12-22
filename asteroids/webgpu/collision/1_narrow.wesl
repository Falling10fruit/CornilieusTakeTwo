import package::misc;

@group(0) @binding(0) var<storage, read_write> debug:u32;
@group(0) @binding(1) var<storage, read_write> indirect:vec3u;

@group(1) @binding(0) var<storage, read_write> player:vec4u;
@group(1) @binding(1) var<storage, read_write> entity_count:atomic<u32>;
@group(1) @binding(2) var<storage, read_write> entities:array<vec4u>;
@group(1) @binding(3) var<storage, read_write> chunk_offsets:array<u32>;
@group(1) @binding(4) var<storage, read> entity_data:array<u32>;

@group(2) @binding(0) var<storage, read_write> collision_pair_count:u32;
@group(2) @binding(1) var<storage, read_write> collision_pair_prefix:array<u32>;
@group(2) @binding(2) var<storage, read_write> collision_pair_indicies:array<vec2u>;

// special thanks to Reducible: https://www.youtube.com/watch?v=ajv46BSqcK4
fn vornoi_check(point_c:vec2f, point_b:vec2f, point_a:vec2f) -> bool {
    let delta_ab = point_b - point_a;
    let delta_ac = point_c - point_a;

    let normal_ab = misc::perp_vec(delta_ab, -delta_ac);
    if (dot(normal_ab, point_a) > 0) { return false; }
    let normal_ac = misc::perp_vec(delta_ac, -delta_ab);
    if (dot(normal_ac, point_a) > 0) { return false; }

    return true;
}

struct Support {
    verts: u32,
    point: vec2f
}
fn support(dir_vec:vec2f, bound_0:misc::Bound, bound_1:misc::Bound) -> Support {
    let vert_0 = peak_vert(dir_vec, bound_0);
    let vert_1 = peak_vert(-dir_vec, bound_1);
    return Support(
        vert_0.idx + (vert_1.idx << 4),
        vert_1.pos - vert_0.pos
    );
}

struct Vertex {
    idx: u32,
    pos: vec2f
}
fn peak_vert(dir_vec:vec2f, bound:misc::Bound) -> Vertex {
    var point_idx = 0u;
    let this_pos = get_translated_node(bound.nodes, point_idx, dir_vec);
    let this_dot = dot(dir_vec, this_pos);
    
    point_idx = shift_idx(point_idx, bound.nodes_count, 1);
    let ascend_pos = get_translated_node(bound.nodes, point_idx, dir_vec);
    let ascend_dot = dot(dir_vec, ascend_pos);

    point_idx = shift_idx(point_idx, bound.nodes_count, -2);
    let descend_pos = get_translated_node(bound.nodes, point_idx, dir_vec);
    let descend_dot = dot(dir_vec, descend_pos);

    var slope = 0;
    if (ascend_dot > this_dot) {
        slope = 1;
        point_idx = shift_idx(point_idx, bound.nodes_count, 2);
    } else if (descend_dot > this_dot) {
        slope = -1;
    } else { return Vertex(0, this_pos); } 
    
    var curr_pos = get_translated_node(bound.nodes, point_idx, dir_vec);
    var curr_dot = dot(dir_vec, curr_pos);
    for (var i = 1u; i < bound.nodes_count/2; i++) {
        point_idx = shift_idx(point_idx, bound.nodes_count, slope);
        curr_pos = get_translated_node(bound.nodes, point_idx, dir_vec);
        let new_dot = dot(dir_vec, curr_pos);

        if (new_dot < curr_dot) { break; }
        curr_dot = new_dot;
    }

    return Vertex(point_idx, curr_pos);
}

fn shift_idx(curr_index:u32, size:u32, shift:i32) -> u32 {
    let i_size = i32(size);
    let shifted = (i32(curr_index) + shift) % i_size;
    return u32((shifted + i_size) % i_size);
}

fn get_translated_node(nodes_array:array<u32, 16>, node_index:u32, rot_vec:vec2f) -> vec2f {
    let node = unpack2x16float(nodes_array[node_index]);
    return vec2f(
        node.x * rot_vec.x - node.y * rot_vec.y,
        node.x * rot_vec.y + node.y * rot_vec.x
    );
}

const other_points_idx:array<array<u32, 2>, 3> = array(
    array(1u, 2u),
    array(2u, 0u),
    array(0u, 1u)
);
struct ClosestEdge {
    normal:vec2f,
    idx_to_replace:u32
}
fn get_closest_edge(a_idx:u32, triangle:ptr<function, array<Support, 3>>) -> ClosestEdge {
    let point_a = triangle[a_idx].point;
    let point_b = triangle[other_points_idx[a_idx][0]].point;
    let point_c = triangle[other_points_idx[a_idx][1]].point;

    let delta_ab = point_b - point_a;
    let delta_ac = point_c - point_a;
    // pretty sure that ab is never the closest to the origin
    let normal_ab = misc::perp_vec(delta_ab, -delta_ac);
    if (dot(normal_ab, point_a) < 0) { return ClosestEdge(normal_ab, other_points_idx[a_idx][0]); }
    let normal_ac = misc::perp_vec(delta_ac, -delta_ab);
    if (dot(normal_ac, point_a) < 0) { return ClosestEdge(normal_ac, other_points_idx[a_idx][1]); }
}

@compute @workgroup(256) fn gjk_time(
    @builtin(global_invocation_id) global_id:vec3u
) { if (global_id.x >= collision_pair_count) { return; }
    let pair_info = collision_pair_indicies[global_id.x];
    
    let bound_0 = misc::get_bound_info(pair_info.x, &entities, &entity_data);
    let bound_1 = misc::get_bound_info(pair_info.y, &entities, &entity_data);
    var triangle:array<Support, 3>;

    let rand_norm = f32(misc::pcg_hash(global_id.x) >> 1)/f32(1u << 31);
    let rand_dir = rand_norm * 2 * 3.1415926535;

    let dir_vec_0 = vec2f(cos(rand_dir), sin(rand_dir));
    let support_0 = support( dir_vec_0, bound_0, bound_1);
    let support_1 = support(-dir_vec_0, bound_0, bound_1);

    if (dot(support_1.point, -dir_vec_0) < 0.0) { return; }

    let delta_01 = support_1.point - support_0.point;
    let perp_dir_vec =  misc::perp_vec(delta_01, -support_0.point);
    let support_2 = support(perp_dir_vec, bound_0, bound_1);

    if (dot(support_2.point, -perp_dir_vec) < 0.0) { return; }

    var a_idx = 2u;
    for (var i = 0u; i < 20; i++) {
        let closest_edge_info = get_closest_edge(a_idx, &triangle);

        let new_support = support(closest_edge_info.normal, bound_0, bound_1);
        let b_verts = triangle[other_points_idx[a_idx][0]].verts;
        let c_verts = triangle[other_points_idx[a_idx][1]].verts;
        if (new_support.verts == b_verts || new_support.verts == c_verts) { return; }

        a_idx = closest_edge_info.idx_to_replace;
        triangle[a_idx] = new_support;

        if (vornoi_check(
            triangle[a_idx].point,
            triangle[other_points_idx[a_idx][0]].point,
            triangle[other_points_idx[a_idx][1]].point,
        )) { break; }
    }

    let bound_1_size = misc::get_bounds_count_from_entity_data(entity_data[bound_1.entity_type]);
    let mark_idx = global_id.x - bound_1.id - bound_0.id * bound_1_size;
    collision_pair_indicies[mark_idx].x |= 1u << 31;
}