package main

import "core:fmt"
import "core:mem"
import rl "vendor:raylib"

trace_level :: struct {
    label: string,
    value: i32,
}

trace_instance :: struct {
    level_idx : int,
    duration  : i32
}

trace :: struct {
    label   : string,
    levels  : []trace_level,
    timeline: []trace_instance,
    height  : i32,
}

main :: proc() {
    t_allocator : mem.Tracking_Allocator
    mem.tracking_allocator_init(&t_allocator, context.allocator)
    context.allocator = mem.tracking_allocator(&t_allocator)

    defer {
        if len(t_allocator.allocation_map) > 0 {
            fmt.eprintf("=== %v allocations not freed: ===\n", len(t_allocator.allocation_map))
            for _, entry in t_allocator.allocation_map {
                fmt.eprintf("- %v bytes @ %v\n", entry.size, entry.location)
            }
        }

        if len(t_allocator.bad_free_array) > 0 {
            fmt.eprintf("=== %v incorrect frees: ===\n", len(t_allocator.bad_free_array))
            for entry in t_allocator.bad_free_array {
                fmt.eprintf("- %p @ %v\n", entry.memory, entry.location)
            }
        }

        mem.tracking_allocator_destroy(&t_allocator)
    }

    rl.SetConfigFlags({.WINDOW_RESIZABLE})
    rl.InitWindow(800, 600, "tracer")
    rl.SetTargetFPS(60)

    traces : [2]trace
    traces[0] = trace {
        label = "Process 0",
        levels = []trace_level {
            { value = -1, label = "Blocked" },
            { value =  0, label = "Ready"   },
            { value =  1, label = "Running" },
        },
        timeline = []trace_instance {
            { level_idx = 2, duration = 3},
            { level_idx = 0, duration = 3},
            { level_idx = 1, duration = 2},
            { level_idx = 2, duration = 2},
        }
    }
    traces[1] = trace {
        label = "Process 1",
        levels = []trace_level {
            { value = -1, label = "Blocked" },
            { value =  0, label = "Ready"   },
            { value =  1, label = "Running" },
        },
        timeline = []trace_instance {
            { level_idx = 1, duration = 3},
            { level_idx = 2, duration = 5},
        }
    }

    font_size : i32 = 18

    level_label_margin_y := font_size * 1;
    level_label_height := font_size + level_label_margin_y

    for &trace in traces {
        height_low : i32 = 0
        height_high : i32 = 0
        for level in trace.levels {
            if level.value < height_low {
                height_low = level.value
            }

            if level.value > height_high {
                height_high = level.value
            }
        }
        trace.height = height_high - height_low + 1
        trace.height *= level_label_height
    }

    trace_instance_length :: 20

    for !rl.WindowShouldClose() {
        rl.BeginDrawing()
        {
            rl.ClearBackground(rl.BLACK)
            pad_x : i32 = 10
            level_label_offset_x : i32 = 120
            start_x : i32 = pad_x
            start_y := i32(f32(rl.GetScreenHeight()) * 0.9)
            for x := start_x + level_label_offset_x + 100; x < rl.GetScreenWidth(); x += trace_instance_length {
                rl.DrawLine(x, 0, x, rl.GetScreenHeight(),{10, 10, 10, 255})
            }
            for trace in traces {
                start_y -= trace.height/2
                rl.DrawText(fmt.ctprintf("%s", trace.label), start_x, start_y, font_size, rl.BLUE)
                for level, i in trace.levels {
                    y := start_y + level.value * trace.height/i32(len(trace.levels))
                    rl.DrawText(fmt.ctprintf("%s", level.label), start_x + level_label_offset_x, y, font_size, rl.BLUE)
                    rl.DrawLine(start_x + level_label_offset_x + 100, y + font_size/2, rl.GetScreenWidth(), y + font_size/2, {10, 10, 10, 255})
                }
                x := start_x + level_label_offset_x + 100
                last_level_idx := -1
                for instance in trace.timeline {
                    level := trace.levels[instance.level_idx]
                    y := start_y + level.value * trace.height/i32(len(trace.levels)) - font_size/2
                    rl.DrawLine(x, y + font_size, x + trace_instance_length * instance.duration, y + font_size, rl.GREEN)
                    if last_level_idx >= 0 {
                        last_level := trace.levels[last_level_idx]
                        y_last := start_y + last_level.value * trace.height/i32(len(trace.levels)) - font_size/2
                        rl.DrawLine(x, y + font_size, x, y_last + font_size, rl.GREEN)
                    } 
                    last_level_idx = instance.level_idx
                    x += trace_instance_length * instance.duration
                }

                start_y -= 2 * level_label_margin_y + trace.height/2
            }
        }
        rl.EndDrawing()

        free_all(context.temp_allocator)
    }

}
