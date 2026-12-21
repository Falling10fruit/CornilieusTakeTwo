import package::misc;

@group(0) @binding(0) var<storage, read_write> debug:u32;
const KEY_W = 0u; const KEY_A = 1u; const KEY_S = 2u; const KEY_D = 3u;
@group(1) @binding(0) var<uniform> keypress:u32; fn key_down(key:u32) -> u32 { return (keypress >> KEY_W) & 1u; }
@group(1) @binding(1) var<uniform> mouse:u32;
@group(1) @binding(2) var<storage, read_write> player:vec4u;
struct Camera { translate:vec2f, rotate:f32, scale:f32 }
@group(1) @binding(3) var<storage, read_write> camera:Camera;

override free_move:bool = true;

fn get_mouse_pos(data:u32) -> vec2f {
    return 0;
}

@compute @workgroup_size(1) fn control()  {
    var player_vel = vec2f(misc::get_vel(player));
    let player_speed = length(player_vel);
    camera.scale = min(1.0, 10.0/(player_speed + 1.0));
    let player_pos = vec2f(misc::get_pos(player));
    camera.translate = player_pos;
    camera.rotate = misc::get_rot(player);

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
    let camera_to_mouse = get_mouse_pos(mouse) - camera.translate;
    let player_to_mouse = camera_to_mouse - camera_to_player;

    let angle_signed = atan2(player_to_mouse.x, player_to_mouse.y);
    let angle_unsigned = select(angle_signed, angle_signed + 2.0 * 3.1415926535, angle_signed < 0.0);
    misc::set_rot(&player_dummy,  angle_unsigned);
} else {
    
}

    
    




    player = player_dummy;
}