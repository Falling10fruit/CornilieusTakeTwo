import { createShaderModule, link } from "wesl";
import collision_0_wesl from "./../webgpu/collision/0_broad.wesl?link"
import collision_1_wesl from "./../webgpu/collision/1_narrow.wesl?link"
import collision_2_wesl from "./../webgpu/collision/2_collision?link"
const linked_wesls = {
  collision_0_wesl: await link({ ...collision_0_wesl }),
  collision_1_wesl: await link({ ...collision_1_wesl }),
  collision_2_wesl: await link({ ...collision_2_wesl }),
}
const bind_group_layouts:Record<string, Array<GPUBindGroupLayout>> = {
  collision: [
    window.compute.asteroids.meta.bind_group_layout,
    window.compute.asteroids.general.bind_group_layout,
    window.compute.asteroids.collision.bind_group_layout,
    window.compute.asteroids.collision_broad.bind_group_layout,
  ],
}

interface PipelineEntry { shader_name:string, bind_group_layouts:Array<GPUBindGroupLayout> }
const pipeline_list:Record<string, PipelineEntry> = {
  broad_count:         { shader_name: "collision_0_wesl", bind_group_layouts: bind_group_layouts.collision },
  broad_prefix_count:  { shader_name: "collision_0_wesl", bind_group_layouts: bind_group_layouts.collision },
  broad_prefix_global: { shader_name: "collision_0_wesl", bind_group_layouts: bind_group_layouts.collision },
  broad_prefix:        { shader_name: "collision_0_wesl", bind_group_layouts: bind_group_layouts.collision },
  broad_load:          { shader_name: "collision_0_wesl", bind_group_layouts: bind_group_layouts.collision },
  gjk_time:            { shader_name: "collision_1_wesl", bind_group_layouts: bind_group_layouts.collision },
  collide:             { shader_name: "collision_2_wesl", bind_group_layouts: bind_group_layouts.collision },
}

function return_shaders(device: GPUDevice) {
  return Object.fromEntries(Object.entries(linked_wesls).map(([name, linked_wesl]) =>
    [name, createShaderModule(linked_wesl, device, { label: `${name} shader module` })]
  ));
}

async function return_compute_pipelines(device: GPUDevice) {
  const shader_list = return_shaders(device);
  const pipeline_array = await Promise.all(Object.entries(pipeline_list).map(
    ([entry_name, pipeline_info]) => create_pipeline(device, shader_list, entry_name, pipeline_info)
  ));
  
  return Object.fromEntries(Object.entries(pipeline_list).map(
    ([entry_name, _], index) => [entry_name, pipeline_array[index]]
  ));
}

async function create_pipeline(
  device: GPUDevice, shader_list: Record<string, GPUShaderModule>,
  entry_name: string, {shader_name, bind_group_layouts}: PipelineEntry
):Promise<GPUComputePipeline> {
  return device.createComputePipelineAsync({
    label: `${entry_name} pipeline`,
    layout: device.createPipelineLayout({
      label: `${entry_name} pipeline layouts`,
      bindGroupLayouts: bind_group_layouts
    }),
    compute: {
      module: shader_list[shader_name],
      entryPoint: entry_name,
      constants: {
        "seed": Date.now() & 0xFFFFFFFF,
        "viewport_width": window.innerWidth,
        "viewport_height": window.innerHeight,
      }
    }
  })
}

function game_tick(encoder:GPUCommandEncoder, compute_pipelines:Record<string, GPUComputePipeline>) {
  const pass = encoder.beginComputePass({ label: "game tick compute pass" });

  pass.setBindGroup(0, window.compute.asteroids.meta.bind_group);
  pass.setBindGroup(1, window.compute.asteroids.general.bind_group);
  pass.setBindGroup(2, window.compute.asteroids.collision.bind_group);
  pass.setBindGroup(3, window.compute.asteroids.collision_broad.bind_group);

  pass.setPipeline(compute_pipelines["broad_count"]);
  pass.setPipeline(compute_pipelines["broad_prefix_count"]);
  pass.setPipeline(compute_pipelines["broad_prefix_global"]);
  pass.setPipeline(compute_pipelines["broad_prefix"]);
  pass.setPipeline(compute_pipelines["broad_load"]);
  pass.setPipeline(compute_pipelines["gjk_time"]);
  pass.setPipeline(compute_pipelines["collide"]);

  pass.end();
}

export { return_compute_pipelines, game_tick }