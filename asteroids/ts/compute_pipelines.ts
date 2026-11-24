import { createShaderModule, link } from "wesl";
import wesl from "./../webgpu/main.wesl?link"
const linked_wesl = await link({...wesl})

async function encode_pipelines_to_pass(pass:GPUComputePassEncoder, pipelines:Record<string, GPUComputePipeline>, device:GPUDevice) {
}

async function return_compute_pipelines(device:GPUDevice) {
    const shader = createShaderModule(linked_wesl, device, { label: 'compute shader module' });
    return {
        "plant_bombs": create_pipeline(device, shader, "plant_bombs"),
        "mark_squares": create_pipeline(device, shader, "mark_squares")
    } // Promise.all(ENTRY_DETAILS.map(({ fn_name }, index) => ));
}

async function create_pipeline(device:GPUDevice, shader:GPUShaderModule, fn_name:string) {
    return device.createComputePipelineAsync({
        label: `${fn_name} pipeline`,
        layout: device.createPipelineLayout({
            label: `${fn_name} pipeline layouts`,
            bindGroupLayouts: [
                window.compute.minesweeper.bind_group_layout,
                window.compute.debug.bind_group_layout
            ]
        }),
        compute: {
            module: shader,
            entryPoint: fn_name,
            constants: {
                "seed": Date.now() & 0xFFFFFFFF,
                "viewport_width": window.innerWidth,
                "viewport_height": window.innerHeight,
            }
        }
    })
}

export { return_compute_pipelines, encode_pipelines_to_pass }