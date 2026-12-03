import Foundation

/// The allocator keeps freed memory for reuse, so closing a window barely
/// lowers the app's footprint. After closing something big (settings, the
/// popover, the picker), ask it to hand free pages back to macOS.
enum MemoryRelief {
    @MainActor
    static func soon() {
        // Let the closed views and layers deallocate first.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            malloc_zone_pressure_relief(nil, 0)
        }
    }
}
