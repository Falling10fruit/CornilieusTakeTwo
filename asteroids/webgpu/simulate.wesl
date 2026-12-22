@group(0) @binding(0) var<storage, read_write> debug:u32;
@group(0) @binding(1) var<storage, read_write> indirect:vec3u;
@group(0) @binding(2) var<uniform> delta_time:f32;

@group(1) @binding(0) var<storage, read_write> player:vec4u;
@group(1) @binding(1) var<storage, read_write> entity_count:atomic<u32>;
@group(1) @binding(2) var<storage, read_write> entities:array<vec4u>;
@group(1) @binding(3) var<storage, read_write> chunk_offsets:array<u32>;
@group(1) @binding(4) var<storage, read> entity_data:array<u32>;



@compute @workgroup_size(256) fn tick(
    @builtin(global_invocation_id) global_id:vec3u
) { if (global_id.x > atomicLoad(&entity_count)) { return; }

    let entity_vec = entities[global_id.x];
    
}