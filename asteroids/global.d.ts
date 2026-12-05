/// <reference types="@webgpu/types" />
/// <reference types="wesl-plugin/suffixes" />

declare global {
    interface SubgroupBuffers {
        copied_buffer: GPUBuffer,
        pasted_buffer: GPUBuffer,
        bind_group: GPUBindGroup
    }

    interface asteroids_bind_group_0 {
        /** @group(0) @binding(0) var<storage, read_write> player:vec4u;
         * ```
         * status   |           chunk
         * 01010101 | 01010101 01010101 01010101 (x)
         * x pos    y pos    x vel    y vel
         * 01010101 01010101 01010101 01010101 (y)
         * rotation          rotation vel
         * 01010101 01010101 01010101 01010101 (z)
         * parent id                  |entity type
         * 01010101 01010101 01010101 | 01010101 (w)
         *
         * status bits:
         * player only:     recoil cycle   health left | dies
         * 010                  10              10     |  1
         * ```
        */
        player_buffer:GPUBuffer,
        /** @group(0) @binding(1) var<storage, read_write> asteroids:array<vec4u>;
         * ```
         * status   |           chunk
         * 01010101 | 01010101 01010101 01010101 (x)
         * x pos    y pos    x vel    y vel
         * 01010101 01010101 01010101 01010101 (y)
         * rotation          rotation vel
         * 01010101 01010101 01010101 01010101 (z)
         * parent id                  | entity type
         * 01010101 01010101 01010101 | 01010101 (w)
         *
         * status bits:
         * player only:     recoil cycle   health left | dies
         * 010                  10              10     |  1
         * ```
        */
        asteroids_buffer:GPUBuffer,
        /** @group(0) @binding(2) var<storage, read_write> chunk_offsets:array<u32>; */
        chunk_offsets_buffer:GPUBuffer,
        /** @group(0) @binding(3) var<storage, read> entity_data:array<u32>;
         * ```
         * first bound index          | bounds count
         * 01010101 01010101 01010101 |   01010101 (entity_data)
         * first node idx from last bound | node count
         * 010101010101 010101010101      | 01010101 (bound data)
         * y_pos (f16)      x_pos (f16)
         * 0101010101010101 0101010101010101 (node data)
         * ```
        */
        entity_data_buffer:GPUBuffer
        bind_group_layout:GPUBindGroupLayout;
        bind_group:GPUBindGroup;
    }

    interface asteroids_bind_group_1 {
        /** @group(1) @binding(0) var<storage, read_write> collision_pair_prefix:array<u32>; */
        collision_pair_prefix_buffer:GPUBuffer;
        bind_group_layout:GPUBindGroupLayout;
        bind_group:GPUBindGroup;
    }

    interface asteroids_bind_group_2 {
        /** @group(2) @binding(0) var<storage, read_write> prefix_global:array<u32>; */
        prefix_global_buffer:GPUBuffer;
        bind_group_layout:GPUBindGroupLayout;
        bind_group:GPUBindGroup;
    }

    interface Window {
        NO_OF_ASTEROIDS:number;

        mouse: {
            down:boolean;
            /** 0: left | 1 right
             * Set upon mouse down
            */
            button:number;
            pos:{x:number,y:number}
        }

        compute: {
            timing: {
                query_set: GPUQuerySet;
                resolve_buffer: GPUBuffer;
                /** mapped buffers to be unmapped to recieve gpu time */
                mapped_timed_buffers:Array<GPUBuffer>;
            };

            debug: {
                /** Buffer to contain the debug information to be copied to the unmapped buffers */
                copied_buffer: GPUBuffer;
                bind_group_layout: GPUBindGroupLayout;
                bind_group: GPUBindGroup;

                /** Unmapped buffer to recieve info and get mapped once */
                buffer: GPUBuffer;
            };

            asteroids: [
                asteroids_bind_group_0,
                asteroids_bind_group_1,
                asteroids_bind_group_2,
            ]
            
        }
        
        render: {
            /** canvas dimensions */
            viewport_buffer: GPUBuffer;
            /** Extracted screen pixels for eyedropper */
            frame_buffer: GPUBuffer;

            bind_group_layout: GPUBindGroupLayout;
            bind_group: GPUBindGroup;
        };
    }

    
    declare module '*.wgsl?raw' {
        const value: string;
        export default value;
    }
}

export {};