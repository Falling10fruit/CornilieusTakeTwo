import { process_entity_json, ColliderData, BufferInfo } from "./json_processing/return_entity_data";

const QUERY_SET_COUNT = 2;

async function create_gpu_objects(device: GPUDevice, ctx: GPUCanvasContext) {
  const entity_json_processed = await process_entity_json();
  
  window.compute = {
    timing: create_timing_objects(device),
    unmapped_debug_buffer: device.createBuffer({
      label: "unmapped debug buffer",
      size: 4,
      usage: GPUBufferUsage.MAP_READ | GPUBufferUsage.MAP_WRITE
    }),
    
    meta:            create_meta_objects(device),
    general:         create_general_objects(device, entity_json_processed.colliders.entity_data),
    collision:       create_collision_objects(device),
    collision_broad: create_collision_broad_objects(device, entity_json_processed.colliders.entity_aabb), 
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

function create_meta_objects(device: GPUDevice):Window['compute']['meta']  {
  const debug_buffer = device.createBuffer({
    label: `deug buffer to be copied from`,
    size: 4,
    usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_DST | GPUBufferUsage.COPY_SRC
  });
  const indirect_buffer = device.createBuffer({
    label: `indirect buffer`,
    size: window.NO_OF_ENTITIES * 4 * 4,
    usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_SRC | GPUBufferUsage.COPY_DST
  });
  const delta_time_buffer = device.createBuffer({
    label: "delta time buffer",
    size: 4,
    usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_SRC
  });
  
  const bind_group_layout = device.createBindGroupLayout({
    label: `meta bind group layout`,
    entries: [
      { binding: 0, visibility: GPUShaderStage.COMPUTE, buffer: { type: "storage" } },
      { binding: 1, visibility: GPUShaderStage.COMPUTE, buffer: { type: "storage" } },
      { binding: 2, visibility: GPUShaderStage.COMPUTE, buffer: { type: "uniform" } },
    ]
  })
  return {
    debug_buffer,
    indirect_buffer,
    delta_time_buffer,
    bind_group_layout,
    bind_group: device.createBindGroup({
      label: `meta bind group`,
      layout: bind_group_layout,
      entries: [
        { binding: 0, resource: { buffer: debug_buffer } },
        { binding: 1, resource: { buffer: indirect_buffer } },
        { binding: 2, resource: { buffer: delta_time_buffer } },
      ]
    }),
  }
}

function create_general_objects(device:GPUDevice, entity_data:BufferInfo):Window['compute']['general'] {
  const player_buffer = device.createBuffer({
    label: `player buffer`,
    size: 4 * 4,
    usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_DST | GPUBufferUsage.COPY_SRC
  });
  const entity_count_buffer  = device.createBuffer({
    label: "entity count buffer",
    size: 4,
    usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_DST | GPUBufferUsage.COPY_SRC
  })
  const entities_buffer = device.createBuffer({
    label: `entities buffer`,
    size: window.NO_OF_ENTITIES * 4 * 4,
    usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_DST | GPUBufferUsage.COPY_SRC
  });
  const chunk_offsets_buffer = device.createBuffer({
    label: `chunk offsets buffer`,
    size: window.NO_OF_ENTITIES * 4,
    usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_DST | GPUBufferUsage.COPY_SRC
  });

  const entity_data_buffer = device.createBuffer({
    label: `entity data buffer`,
    size: entity_data.size * 4,
    usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_SRC
  });
  device.queue.writeBuffer(entity_data_buffer, 0, entity_data.data);

  const bind_group_layout = device.createBindGroupLayout({
    label: `compute general bind group layout`,
    entries: [
      { binding: 0, visibility: GPUShaderStage.COMPUTE, buffer: { type: "storage" } },
      { binding: 1, visibility: GPUShaderStage.COMPUTE, buffer: { type: "storage" } },
      { binding: 2, visibility: GPUShaderStage.COMPUTE, buffer: { type: "storage" } },
      { binding: 3, visibility: GPUShaderStage.COMPUTE, buffer: { type: "storage" } },
      { binding: 4, visibility: GPUShaderStage.COMPUTE, buffer: { type: "storage" } },
    ]
  });
  return {
    player_buffer,
    entities_buffer,
    entity_count_buffer,
    chunk_offsets_buffer,
    entity_data_buffer,

    bind_group_layout,
    bind_group: device.createBindGroup({
      label: `compute general bind group`,
      layout: bind_group_layout,
      entries: [
        { binding: 0, resource: { buffer: player_buffer } },
        { binding: 1, resource: { buffer: entities_buffer } },
        { binding: 2, resource: { buffer: chunk_offsets_buffer } },
        { binding: 3, resource: { buffer: entity_data_buffer } }
      ]
    })
  }
}

function create_collision_objects(device: GPUDevice):Window['compute']['collision'] {
  const pair_count_buffer = device.createBuffer({
    label: "collision pairs count buffer",
    size: 4,
    usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_DST | GPUBufferUsage.COPY_SRC
  });
  const pair_prefix_buffer = device.createBuffer({
    label: "collision pairs prefix buffer",
    size: 4 * window.NO_OF_ENTITIES,
    usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_DST | GPUBufferUsage.COPY_SRC
  });
  const pair_indicies_buffer = device.createBuffer({
    label: "collision pairs indicies buffer",
    size: 4 * window.NO_OF_ENTITIES,
    usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_DST | GPUBufferUsage.COPY_SRC
  });
  
  const bind_group_layout = device.createBindGroupLayout({
    label: "collision bind group layout",
    entries: [
      { binding: 0, visibility: GPUShaderStage.COMPUTE, buffer: { type: "storage" } },
      { binding: 1, visibility: GPUShaderStage.COMPUTE, buffer: { type: "storage" } },
      { binding: 2, visibility: GPUShaderStage.COMPUTE, buffer: { type: "storage" } },
    ]
  });
  return {
    pair_count_buffer,
    pair_prefix_buffer,
    pair_indicies_buffer,
    
    bind_group_layout,
    bind_group: device.createBindGroup({
      label: `collision bind group`,
      layout: bind_group_layout,
      entries: [
        { binding: 0, resource: { buffer: pair_count_buffer } },
        { binding: 1, resource: { buffer: pair_prefix_buffer } },
        { binding: 2, resource: { buffer: pair_indicies_buffer } },
      ]
    })
  }
}

function create_collision_broad_objects(device:GPUDevice, entity_aabb:BufferInfo):Window['compute']['collision_broad'] {
  const prefix_global_buffer = device.createBuffer({
    label: "prefix global buffer",
    size: 4 * window.NO_OF_ENTITIES / 256 / 16,
    usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_DST | GPUBufferUsage.COPY_SRC
  });
  const entity_widths_buffer = device.createBuffer({
    label: "entity widths buffer",
    size: entity_aabb.size,
    usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_DST | GPUBufferUsage.COPY_SRC
  }); device.queue.writeBuffer(entity_widths_buffer, 0, entity_aabb.data);
  
  const bind_group_layout = device.createBindGroupLayout({
    label: "collision pairs prefix bind group layout",
    entries: [ { binding: 0, visibility: GPUShaderStage.COMPUTE, buffer: { type: "storage" } }]
  });
  return {
    prefix_global_buffer,
    entity_widths_buffer,
    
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
        { binding: 1, resource: { buffer: window.compute.collision.pair_prefix_buffer } },
      ]
    })
  }
}

export { create_gpu_objects }