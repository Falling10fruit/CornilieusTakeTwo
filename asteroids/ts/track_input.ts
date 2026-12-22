const array_buffer = new ArrayBuffer(4);
const float16_view = new Float16Array(array_buffer);
const uint32_view = new Uint32Array(array_buffer);

function add_listeners(device: GPUDevice) {
  window.onmousedown = (e) => {
    window.mouse.down = true;
    if (e.button == 0) window.mouse.button = 0;
    if (e.button == 2) window.mouse.button = 1;

    update_buffer(device);
  };

  window.onmousemove = (e) => {
    window.mouse.pos.x = e.clientX;
    window.mouse.pos.y = e.clientY;

    update_buffer(device);
  }
}

function update_buffer(device:GPUDevice) {
  float16_view[0] = window.mouse.pos.x;
  float16_view[1] = window.mouse.pos.y;

  uint32_view[0] &= ~(1 << 16) & ~1;
  uint32_view[0] += (Number(window.mouse.down) << 16) + window.mouse.button;

  device.queue.writeBuffer(window.mouse.buffer, 0, array_buffer);
}

export { add_listeners }