#include "register_types.h"

#include "fish_swim_core.h"

#include <gdextension_interface.h>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

using namespace godot;

void initialize_fish_swim_module(ModuleInitializationLevel p_level) {
	if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE) {
		return;
	}
	GDREGISTER_CLASS(FishSwimCore);
}

void uninitialize_fish_swim_module(ModuleInitializationLevel p_level) {
}

extern "C" {
// The entry point named in game/native/fish_swim.gdextension.
GDExtensionBool GDE_EXPORT fish_swim_library_init(GDExtensionInterfaceGetProcAddress p_get_proc_address, const GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *r_initialization) {
	GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);
	init_obj.register_initializer(initialize_fish_swim_module);
	init_obj.register_terminator(uninitialize_fish_swim_module);
	init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return init_obj.init();
}
}
