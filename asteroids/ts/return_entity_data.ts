import entity_data from "./../misc/entity_data.json";

interface EntityJSONProcessed {
    colliders: {
        entity_data_buffer_size:number;
        entity_data_buffer_data:ArrayBuffer;
    }
}

export default function process_entity_json():EntityJSONProcessed {
    let data_size = 0;
    let memory_offsets:Array<number> = [];
    entity_data.colliders.forEach((entity, index) => {
        // first bound index          | bounds count
        // 01010101 01010101 01010101 |   01010101 (entity_data)
        data_size += 1;
        
        entity.bounds.forEach(bound => {
            // first node idx offset from last bound | node count
            // 01010101 01010101 01010101            | 01010101 (bound data)
            data_size += 1;

            // y_pos (f16)      x_pos (f16)
            // 0101010101010101 0101010101010101 (node data)
            data_size += bound.length;
        });

        memory_offsets.push(data_size - index - 1);
    });
    
    let entity_data_array = new ArrayBuffer(data_size);
    let u32_view = new Uint32Array(entity_data_array);
    let f16_view = new Float16Array(entity_data_array);
    
    entity_data.colliders.forEach((entity, entity_index) => {
        let first_bound_offset = memory_offsets[entity_index] + entity_data.colliders.length;
        u32_view[entity_index] =
            (first_bound_offset << 8) +
            entity.bounds.length;
        
        entity.bounds.forEach((bound, bound_index) => {
            u32_view[first_bound_offset + bound_index] = bound.length;

            bound.forEach((node, index) => {
                let node_index = first_bound_offset + entity.bounds.length + index;
                f16_view[2 * node_index + 0] = node[0];
                f16_view[2 * node_index + 1] = node[1];
            });
        });
    });

    return {
        colliders: {
            entity_data_buffer_size: data_size,
            entity_data_buffer_data: entity_data_array
        }
    }
}