import entity_data from "../../misc/entity_data.json";

interface EntityJSONProcessed {
    colliders: {
        entity_data:BufferInfo;
        entity_aabb:BufferInfo;
    }
}

interface BufferInfo {
    size:number;
    data:ArrayBuffer
}

export default async function process_entity_json():Promise<EntityJSONProcessed> {
    const [collider_bounds, entity_aabb] = await Promise.all([collider_entity_data(), collider_entity_aabb()])

    return {
        colliders: {
            entity_data: collider_bounds,
            entity_aabb
        }
    }
}

async function collider_entity_data():Promise<BufferInfo> {
    const worker = new Worker("./generate_bound_array.ts");
    
    return new Promise((res, rej) => {
        worker.onerror = (err) => {
            rej(err);
            worker.terminate();
        };

        worker.onmessage = (e) => {
            res(e.data);
            worker.terminate(); 
        }
    })
}

async function collider_entity_aabb():Promise<BufferInfo> {
    let size = entity_data.colliders.length;

    const worker = new Worker("./calculate_aabb.ts");
    return new Promise((res, rej) => {
        worker.onerror = (err) => {
            rej(err);
            worker.terminate();
        };

        worker.onmessage = (response:MessageEvent<ArrayBuffer>) => {
            res({ size, data: response.data });
            worker.terminate();
        };
    });
}