import entity_data from "../../misc/entity_data.json";

self.onmessage = () => {
    let data_array = new Float32Array();

    entity_data.colliders.forEach((entity, index) => {
        let entity_x = entity.offset[0];
        let entity_y = entity.offset[1];
        let max_dist_squared = 0;

        entity.bounds.forEach(bound => bound.forEach(node => {
            let relative_x = node[0] - entity_x;
            let relative_y = node[1] - entity_y;
            max_dist_squared = Math.max(relative_x**2 + relative_y**2, max_dist_squared);
        }))
    });

    self.postMessage(data_array);
};