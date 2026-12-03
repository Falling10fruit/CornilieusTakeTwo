import { createShaderModule, link } from "wesl";
import wesl from "./../webgpu/main.wesl?link"
const linked_wesl = await link({...wesl})

async function encode_pipelines_to_pass(pass:GPUComputePassEncoder, pipelines:Record<string, GPUComputePipeline>, device:GPUDevice) {
}

const ENTRY_DETAILS = [
    { fn_name: "broad_count",         workgroup_size: (entity_max_count:number) => 256 },
    { fn_name: "broad_prefix_count",  workgroup_size: (entity_max_count:number) => 256 },
    { fn_name: "broad_prefix_global", workgroup_size: (entity_max_count:number) => 256 },
    { fn_name: "broad_prefix",        workgroup_size: (entity_max_count:number) => 256 },
    { fn_name: "broad_load",          workgroup_size: (entity_max_count:number) => 256 },
]

async function return_compute_pipelines(device:GPUDevice) {
    const shader = createShaderModule(linked_wesl, device, { label: 'compute shader module' });
    const pipeline_output = await Promise.all(ENTRY_DETAILS.map(record => create_pipeline(device, shader, record.fn_name)))

    return Object.fromEntries(ENTRY_DETAILS.map(({ fn_name }, index) => [fn_name, pipeline_output[index]]))
}

async function create_pipeline(device:GPUDevice, shader:GPUShaderModule, fn_name:string) {
    return device.createComputePipelineAsync({
        label: `${fn_name} pipeline`,
        layout: device.createPipelineLayout({
            label: `${fn_name} pipeline layouts`,
            bindGroupLayouts: [
                window.compute.debug.bind_group_layout,
                ...window.compute.asteroids.map(record => record.bind_group_layout)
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