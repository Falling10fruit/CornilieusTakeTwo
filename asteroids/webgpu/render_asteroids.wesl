import package::misc;

struct Sprite { start:vec2f, end:vec2f, center:vec2f }
@group(0) @binding(0) var<storage, read> sprites_data:array<Sprite>;

struct Camera { translate:vec2f, rotate:f32, scale:f32 }
@group(0) @binding(1) var<uniform> camera:Camera;
@group(0) @binding(2) var<uniform> viewport:vec2f;
@group(0) @binding(3) var spritesheet:texture_2d<f32>;
@group(0) @binding(0) var spritesheet_sampler:sampler;

@group(1) @binding(0) var<storage, read_write> player:vec4u;
@group(1) @binding(1) var<storage, read_write> asteroids:array<vec4u>;

const vertex_array = array<vec2f, 3>(
    vec2f(0.0, 2.0),
    vec2f(0.0, 0.0),
    vec2f(2.0, 0.0)
);

struct VertexOutput {
    @builtin(position) position : vec4f,
    triangle_raw:vec2f,
    atlas:vec2f
}

@vertex fn vertex(
    @builtin(vertex_index) vertex_index : u32,
    @builtin(instance_index) instance_index:u32,
) -> VertexOutput {
    let triangle_vert = vertex_array[vertex_index];
    let asteroid_vec = asteroids[instance_index];

    // atlas coordinates
    let sprite_info = sprites_data[misc::get_type(asteroid_vec)];
    let sprite_size = sprite_info.end - sprite_info.start;
    let atlas_vert = triangle_vert * sprite_size;

    // where the entity actually is
    let center_translate = misc::createTranslateMatrix(sprite_info.center);
    let position_translate = misc::createTranslateMatrix(vec2f(misc::get_pos(asteroid_vec)));
    let entity_vertex = position_translate * center_translate * vec3f(atlas_vert, 0.0);

    // entity relative to camera
    let camera_translate = misc::createTranslateMatrix(camera.translate);
    let camera_rotate = misc::createRotateMatrix(camera.rotate);
    let camera_scale = misc::createScaleMatrix(vec2f(camera.scale, camera.scale));
    let final_vertex = camera_scale * camera_rotate * camera_translate * entity_vertex;

    let clip_space = (final_vertex.xy / viewport) * 2.0 - vec2f(1.0, 1.0);

    return VertexOutput(
        vec4f(clip_space, 0.0, 1.0),
        triangle_vert,
        atlas_vert
    );
}

@fragment fn fragment(vertex_out: VertexOutput) -> @location(0) vec4f {
    if (any(vertex_out.triangle_raw > vec2f(1.0, 1.0))) { discard; }

    let uv = vertex_out.atlas / vec2f(textureDimensions(spritesheet));
    let out_color = textureSample(spritesheet, spritesheet_sampler, uv);
    return out_color;
}
