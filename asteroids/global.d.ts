/// <reference types="@webgpu/types" />
/// <reference types="wesl-plugin/suffixes" />

declare global {
  interface SubgroupBuffers {
    copied_buffer: GPUBuffer,
    pasted_buffer: GPUBuffer,
    bind_group: GPUBindGroup
  }

  interface Window {
    NO_OF_ENTITIES:number;

    mouse: {
      down:boolean;
      /** 0: left | 1 right
      * Set upon mouse down
      */
      button:number;
      pos: { x: number, y: number }

      buffer:GPUBuffer;
    }

    keys: {
      'w':bool;
      'a':bool;
      's':bool;
      'd':bool;
      buffer:GPUBuffer;
    }

    compute: {
      timing: {
        query_set: GPUQuerySet;
        resolve_buffer: GPUBuffer;
        /** mapped buffers to be unmapped to recieve gpu time */
        mapped_timed_buffers:Array<GPUBuffer>;
      };

      /** Unmapped buffer to recieve info and get mapped once */
      unmapped_debug_buffer: GPUBuffer;
  
      /**
       * 
       */
      
      /**
        * ```
        * @group(0) @binding(0) var<storage, read_write> debug:u32;
        * @group(0) @binding(1) var<storage, read_write> indirect:vec3u;
        * @group(0) @binding(2) var<uniform> delta_time:f32;
        * ```
      */
      meta: {
        /** Buffer to contain the debug information to be copied to the unmapped buffers */
        debug_buffer: GPUBuffer;
        indirect_buffer: GPUBuffer;
        delta_time_buffer:GPUBuffer;
        bind_group_layout:GPUBindGroupLayout;
        bind_group: GPUBindGroup;
      },
      
      /**
        * ```
        * @group(1) @binding(0) var<storage, read_write> player:vec4u;
        * @group(1) @binding(1) var<storage, read_write> entity_count:atomic<u32>;
        * @group(1) @binding(2) var<storage, read_write> entities:array<vec4u>;
        * @group(1) @binding(3) var<storage, read_write> chunk_offsets:array<u32>;
        * @group(1) @binding(4) var<storage, read> entity_data:array<u32>;
        * ```
      */
      general: {
        player_buffer: GPUBuffer;
        entity_count_buffer:GPUBuffer;
        entities_buffer:GPUBuffer;
        chunk_offsets_buffer:GPUBuffer;
        entity_data_buffer:GPUBuffer;
        bind_group_layout:GPUBindGroupLayout;
        bind_group: GPUBindGroup;
      }, 
      
      /** 
        * ```
        * @group(2) @binding(0) var<storage, read_write> pair_count:u32;
        * @group(2) @binding(1) var<storage, read_write> collision_pair_prefix:array<u32>;
        * @group(2) @binding(2) var<storage, read_write> collision_pair_indicies:array<vec2u>;
        * ```
      */
      collision: {
        pair_count_buffer: GPUBuffer;
        pair_prefix_buffer: GPUBuffer;
        pair_indicies_buffer: GPUBuffer;
        bind_group_layout:GPUBindGroupLayout;
        bind_group:GPUBindGroup;
      },
  
      /**
        * ```
        * @group(3) @binding(0) var<storage, read_write> prefix_global:array<u32>;
        * @group(3) @binding(1) var<storage, read> entity_widths:array<u32>;
        * ```
      */
      collision_broad: {
        prefix_global_buffer:GPUBuffer;
        entity_widths_buffer:GPUBuffer;
        bind_group_layout:GPUBindGroupLayout;
        bind_group:GPUBindGroup;
      } 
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