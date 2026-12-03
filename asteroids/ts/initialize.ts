import process_entity_json from "./json_processing/return_entity_data";

const QUERY_SET_COUNT = 2;

function create_gpu_objects(device:GPUDevice, ctx:GPUCanvasContext) {
    window.compute = {
        timing: create_timing_objects(device),
        debug: create_debug_objects(device),
        asteroids: create_asteroid_objects(device)
    }
    
    // so its bind group can use any resource
    window.render = create_render_objects(device, ctx)
}

function create_timing_objects(device:GPUDevice) {
    return {
        query_set: device.createQuerySet({
            type: "timestamp",
            count: QUERY_SET_COUNT
        }),
        resolve_buffer: device.createBuffer({
            label: " resolve buffer",
            size: QUERY_SET_COUNT * 8,
            usage: GPUBufferUsage.QUERY_RESOLVE | GPUBufferUsage.COPY_SRC
        }),
        mapped_timed_buffers: Array.from({length:3}, () => device.createBuffer({
            label: "query result buffer",
            size: QUERY_SET_COUNT * 8,
            usage: GPUBufferUsage.MAP_READ | GPUBufferUsage.COPY_DST
        }))
    }
}

function create_debug_objects(device:GPUDevice) {
    const copied_buffer = device.createBuffer({
        label: "gpu debug buffer",
        size: 4,
        usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_DST | GPUBufferUsage.COPY_SRC
    });
    const bind_group_layout = device.createBindGroupLayout({
        label: "gpu debug buffer bind group layout",
        entries: [ { binding: 0, visibility: GPUShaderStage.COMPUTE, buffer: { type: "storage" } }]
    })

    return {
        copied_buffer,
        bind_group_layout,
        bind_group: device.createBindGroup({
            label: "gpu debug buffer bind group",
            layout: bind_group_layout,
            entries: [{ binding: 0, resource: { buffer: copied_buffer } }]
        }),

        buffer: device.createBuffer({
            label: "debug buffer",
            size: 4,
            usage: GPUBufferUsage.MAP_READ | GPUBufferUsage.COPY_DST
        })
    }
}

function create_asteroid_objects(device:GPUDevice):[
    asteroids_bind_group_0,
    asteroids_bind_group_1,
    asteroids_bind_group_2,
] {
    return [
        create_asteroid_objects_group_0(device),
        create_asteroid_objects_group_1(device),
        create_asteroid_objects_group_2(device),
    ];
}

function create_asteroid_objects_group_0(device:GPUDevice) {
    const player_buffer = device.createBuffer({
        label: `player buffer`,
        size: 4 * 4,
        usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_DST | GPUBufferUsage.COPY_SRC
    });

    const asteroids_buffer = device.createBuffer({
        label: `asteroids buffer`,
        size: window.NO_OF_ASTEROIDS * 4 * 4,
        usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_SRC
    });

    const chunk_offsets_buffer = device.createBuffer({
        label: `mouse position buffer`,
        size: window.NO_OF_ASTEROIDS * 4,
        usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_SRC
    });

    const entity_json_processed = process_entity_json();
    const entity_data_buffer = device.createBuffer({
        label: `mouse position buffer`,
        size: entity_json_processed.colliders.entity_data_buffer_size * 4,
        usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_SRC
    });
    device.queue.writeBuffer(entity_data_buffer, 0, entity_json_processed.colliders.entity_data_buffer_data);

    const bind_group_layout = device.createBindGroupLayout({
        label: `asteroids bind group layout`,
        entries: [
            { binding: 0, visibility: GPUShaderStage.COMPUTE, buffer: { type: "storage" } },
            { binding: 1, visibility: GPUShaderStage.COMPUTE, buffer: { type: "storage" } },
            { binding: 2, visibility: GPUShaderStage.COMPUTE, buffer: { type: "storage" } },
            { binding: 3, visibility: GPUShaderStage.COMPUTE, buffer: { type: "storage" } },
        ]
    });

    return {
        player_buffer,
        asteroids_buffer,
        chunk_offsets_buffer,
        entity_data_buffer,

        bind_group_layout,
        bind_group: device.createBindGroup({
            label: `minesweeper bind group`,
            layout: bind_group_layout,
            entries: [
                { binding: 0, resource: { buffer: player_buffer } },
                { binding: 1, resource: { buffer: asteroids_buffer } },
                { binding: 2, resource: { buffer: chunk_offsets_buffer } },
                { binding: 3, resource: { buffer: entity_data_buffer } }
            ]
        })
    }
}

function create_asteroid_objects_group_1(device:GPUDevice) {
    const collision_pair_prefix_buffer = device.createBuffer({
        label: "collision pairs prefix buffer",
        size: 4,
        usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_DST | GPUBufferUsage.COPY_SRC
    });
    const bind_group_layout = device.createBindGroupLayout({
        label: "collision pairs prefix bind group layout",
        entries: [ { binding: 0, visibility: GPUShaderStage.COMPUTE, buffer: { type: "storage" } }]
    });

    return {
        collision_pair_prefix_buffer,
        bind_group_layout,
        bind_group: device.createBindGroup({
            label: `collision pairs prefix bind group`,
            layout: bind_group_layout,
            entries: [{ binding: 0, resource: { buffer: collision_pair_prefix_buffer } }]
        })
    }
}

function create_asteroid_objects_group_2(device:GPUDevice) {
    const prefix_global_buffer = device.createBuffer({
        label: "collision pairs prefix buffer",
        size: 4,
        usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_DST | GPUBufferUsage.COPY_SRC
    });
    const bind_group_layout = device.createBindGroupLayout({
        label: "collision pairs prefix bind group layout",
        entries: [ { binding: 0, visibility: GPUShaderStage.COMPUTE, buffer: { type: "storage" } }]
    });

    return {
        prefix_global_buffer,
        bind_group_layout,
        bind_group: device.createBindGroup({
            label: `collision pairs prefix bind group`,
            layout: bind_group_layout,
            entries: [{ binding: 0, resource: { buffer: prefix_global_buffer } }]
        })
    }
}

function create_render_objects(device:GPUDevice, ctx:GPUCanvasContext) {
    const viewport_buffer = device.createBuffer({
        label: "viewport buffer",
        size: 2 * 4,
        usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_SRC | GPUBufferUsage.COPY_DST
    });
    const frame_buffer = device.createBuffer({
        label: "frame buffer",
        size: 4 * ctx.canvas.width * ctx.canvas.height,
        usage: GPUBufferUsage.MAP_READ | GPUBufferUsage.COPY_DST
    });

    const bind_group_layout = device.createBindGroupLayout({
        label: "render buffer bind group layout",
        entries: [
            { binding: 0, visibility: GPUShaderStage.FRAGMENT, buffer: { type: "uniform" } },
            { binding: 1, visibility: GPUShaderStage.FRAGMENT, buffer: { type: "storage" } },
        ]
    });

    return {
        viewport_buffer,
        frame_buffer,

        bind_group_layout,
        bind_group: device.createBindGroup({
            label: "render buffer bind group",
            layout: bind_group_layout,
            entries: [
                { binding: 0, resource: { buffer: viewport_buffer } },
                { binding: 1, resource: { buffer: window.compute.asteroids[0].asteroids_buffer } },
            ]
        })
    }
}

export { create_gpu_objects }