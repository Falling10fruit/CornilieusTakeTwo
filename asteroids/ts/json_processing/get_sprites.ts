import entity_data from "../../misc/entity_data.json";

self.onmessage = () => {
    const array_buffer = new Float32Array(entity_data.sprites.length * 3 * 2);
    entity_data.sprites.forEach((sprite, index) => {
        const base = index * 3 * 2;
        array_buffer[base + 0] = sprite.splice[0];
        array_buffer[base + 1] = sprite.splice[1];
        array_buffer[base + 2] = sprite.splice[2];
        array_buffer[base + 3] = sprite.splice[3];
        array_buffer[base + 4] = sprite.center[0];
        array_buffer[base + 5] = sprite.center[1];
    });
    self.postMessage(array_buffer);
}