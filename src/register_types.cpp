#include "register_types.hpp"

#include <gdextension_interface.h>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

#include "sinks/sinks.hpp"
#include "sources/sources.hpp"
#include "binary_writer.hpp"
#include "binary_reader.hpp"
#include "schema/object_schema.hpp"
#include "schema/binary_base.hpp"

using namespace godot;

void initialize_binot_types(ModuleInitializationLevel p_level) {
  if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE)
		return;

  GDREGISTER_ABSTRACT_CLASS(binot::Sink);
  GDREGISTER_CLASS(binot::MemorySink);
  GDREGISTER_CLASS(binot::FileAccessSink);
  GDREGISTER_CLASS(binot::StreamPeerSink);

  GDREGISTER_ABSTRACT_CLASS(binot::Source);
  GDREGISTER_CLASS(binot::MemorySource);
  GDREGISTER_CLASS(binot::FileAccessSource);
  GDREGISTER_CLASS(binot::StreamPeerSource);

  GDREGISTER_CLASS(binot::ObjectSchema);
  GDREGISTER_CLASS(binot::BinaryBase);

  GDREGISTER_CLASS(binot::BinaryWriter);
  GDREGISTER_CLASS(binot::BinaryReader);
}

void uninitialize_binot_types(ModuleInitializationLevel p_level) {
	if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE)
		return;
}

extern "C" {
	GDExtensionBool GDE_EXPORT binot_library_init(
    GDExtensionInterfaceGetProcAddress p_get_proc_address,
    GDExtensionClassLibraryPtr p_library,
    GDExtensionInitialization *r_initialization
  ) {
		GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);
		init_obj.register_initializer(initialize_binot_types);
		init_obj.register_terminator(uninitialize_binot_types);
		init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);

		return init_obj.init();
	}
}
