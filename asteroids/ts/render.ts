import { createShaderModule, link, LinkedWesl, LinkParams } from "wesl";
import entities_wesl from "./../webgpu/render_entities.wesl?link"

const shader_list:Array<[LinkedWesl, string]> = [
  [await link({ ...entities_wesl }), "render_entities"]
];

async function return_render_pipeline(device: GPUDevice):Promise<Record <string, GPURenderPipeline>> {
  const shaders = shader_list.map(
    ([linked_wesl, entry]) => createShaderModule(linked_wesl, device, { label: `${entry} shader module` })
  );
  
  const pipeline_array = await Promise.all(shaders.map(shader => create_pipeline(device, shader)));
  return Object.fromEntries(shader_list.map(([_, entry], index) => [entry, pipeline_array[index]]));
}

async function create_pipeline(device:GPUDevice, shader:GPUShaderModule):Promise<GPURenderPipeline> {
  return device.createRenderPipelineAsync({
    label: "render buffer pipeline",
      layout: device.createPipelineLayout({
        label: "render buffer pipeline layout",
        bindGroupLayouts: [ window.render.bind_group_layout ]
      }),
      vertex: { module: shader, entryPoint: "vertex" },
      fragment: { module: shader, entryPoint: "fragment",
      targets: [{
      format: navigator.gpu.getPreferredCanvasFormat(),
      blend: {
        color: {
          srcFactor: 'one',
          dstFactor: 'one-minus-src-alpha'
        },
          
        alpha: {
          srcFactor: 'one',
          dstFactor: 'one-minus-src-alpha'
          },
        },
      }]
    },
  });
}

function render_game(command_encoder:GPUCommandEncoder, ctx:GPUCanvasContext, pipelines:Record<string, GPURenderPipeline>) {
   const render_pass = command_encoder.beginRenderPass({
    colorAttachments: [{
      clearValue: [0.0, 0.0, 0.0, 1.0],
      loadOp: `clear`,
      storeOp: `store`,
      view: ctx.getCurrentTexture().createView(),
    }]
  });
  render_pass.setBindGroup(0, window.render.bind_group);

  render_pass.setPipeline(pipelines["render_player"])
  render_pass.draw(3);
  
  render_pass.setPipeline(pipelines["render_entities"]);
  render_pass.draw(3, window.NO_OF_ASTEROIDS);

  render_pass.end();
}

export { return_render_pipeline, render_game }