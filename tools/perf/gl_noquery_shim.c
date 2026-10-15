// Measuring aid, never shipped (Documentation/progress/performance.md,
// "The median frame", 2026-10-11): makes the two GL timestamp queries the
// engine's GLES3 driver issues every frame do nothing
// (GLES3::Utilities::capture_timestamp, "Internal Begin" and "Internal End",
// not tied to any profiler being open). On macOS Apple's OpenGL layer over
// Metal answers glQueryCounter by flushing the context and waiting for the
// GPU, so every frame the main thread stands still until the GPU is done.
// With this shim loaded a frame reads what it would take with an engine
// that does not issue them.
//
// Build (universal):
//   clang -dynamiclib -arch arm64 -arch x86_64 -Wno-deprecated-declarations \
//     -o <out>/gl_noquery_shim.dylib tools/perf/gl_noquery_shim.c -framework OpenGL
// Run (the official editor binary allows DYLD variables):
//   DYLD_INSERT_LIBRARIES=<out>/gl_noquery_shim.dylib <Godot> --path game \
//     --script res://tests/measure_streaming.gd
// Build it outside the repository; the dylib is not kept.
#include <OpenGL/gl3.h>

static void shim_glQueryCounter(GLuint id, GLenum target) {
	(void)id;
	(void)target;
}

static void shim_glGetQueryObjectui64v(GLuint id, GLenum pname, GLuint64 *params) {
	(void)id;
	(void)pname;
	if (params) {
		*params = 0;
	}
}

#define DYLD_INTERPOSE(_replacement, _replacee) \
	__attribute__((used)) static struct { \
		const void *replacement; \
		const void *replacee; \
	} _interpose_##_replacee __attribute__((section("__DATA,__interpose"))) = { \
		(const void *)(unsigned long)&_replacement, (const void *)(unsigned long)&_replacee \
	};

DYLD_INTERPOSE(shim_glQueryCounter, glQueryCounter)
DYLD_INTERPOSE(shim_glGetQueryObjectui64v, glGetQueryObjectui64v)
