import package::misc;

@group(0) @binding(0) var<storage, read_write> debug:u32;
@group(0) @binding(1) var<storage, read_write> indirect:vec3u;
@group(0) @binding(2) var<uniform> delta_time:f32;

@group(1) @binding(0) var<storage, read_write> player:vec4u;
@group(1) @binding(1) var<storage, read_write> entity_count:atomic<u32>;
@group(1) @binding(2) var<storage, read_write> entities:array<vec4u>;

const KEY_W = 0u; const KEY_A = 1u; const KEY_S = 2u; const KEY_D = 3u;
@group(2) @binding(0) var<uniform> keypress:u32; fn key_down(key:u32) -> u32 { return (keypress >> KEY_W) & 1u; }
@group(2) @binding(1) var<uniform> mouse:u32;
struct Camera { translate:vec2f, rotate:f32, scale:f32 }
@group(2) @binding(3) var<storage, read_write> camera:Camera;

override free_move:bool = true;

@compute @workgroup_size(1) fn control()  {
    var player_vel = vec2f(misc::get_vel(player));
    let player_speed = length(player_vel);
    let player_pos = vec2f(misc::get_pos(player));

    var player_dummy = player; // cause you can control a dummy or idk naming conventions
if (free_move) {
    let dir_vec = vec2f(vec2u(
        key_down(KEY_D) - key_down(KEY_A),
        key_down(KEY_W) - key_down(KEY_S)
    ));
    let dir_len_sqrd = dot(dir_vec, dir_vec);
    let dir_norm = select(vec2f(0.0, 0.0), dir_vec * inverseSqrt(dir_len_sqrd), dir_len_sqrd > misc::epsilon);
    player_vel += dir_norm;
    player_vel *= 0.9;

    misc::set_vel(&player_dummy, vec2u(player_vel));

    let camera_to_player = player_pos - camera.translate;
    let camera_to_mouse = unpack2x16float(mouse) - camera.translate;
    let player_to_mouse = camera_to_mouse - camera_to_player;

    let angle_signed = atan2(player_to_mouse.x, player_to_mouse.y);
    let angle_unsigned = select(angle_signed, angle_signed + 2.0 * 3.1415926535, angle_signed < 0.0);
    misc::set_rot(&player_dummy,  angle_unsigned);
} else {
    
} player = player_dummy;

    let recoil = player_dummy.x >> 30;
    if (recoil == 0) {
        if ((((mouse >> 16) & 1u) == 1u) && ((mouse & 1u) == 0u)) {
            var bullet = player_dummy;
            misc::set_type(&bullet, 7u);
            
            let bullet_rot = misc::get_rot(bullet);
            misc::set_vel(&bullet, vec2u(
                u32(cos(bullet_rot) * 10.0),
                u32(sin(bullet_rot) * 10.0)
            ));

            entities[atomicLoad(&entity_count)] = bullet;
            atomicAdd(&entity_count, 1u);
            
            player_dummy.x |= 3u << 30;
        }
    } else {
        player_dummy.x = insertBits(player_dummy.x, recoil - 1, 30, 2);
    }

    camera.scale = min(1.0, 10.0/(player_speed + 1.0));
    camera.translate = player_pos;
    camera.rotate = misc::get_rot(player);

    indirect.x = atomicLoad(&entity_count) / 256 + 1;
}


