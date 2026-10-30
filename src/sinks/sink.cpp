#include "sinks/sink.hpp"

#include <godot_cpp/core/class_db.hpp>

using namespace binot;

bool Sink::write(const uint8_t* _data, const size_t _size) {
  // (void)_data;
  // (void)_size;
  return false;
}

bool Sink::flush() {
  return true;
}

void Sink::close() { /* emtpy */ }

bool Sink::is_valid() const {
  return true;
}

void Sink::_bind_methods() {
  using godot::ClassDB;
  using godot::D_METHOD;

  ClassDB::bind_method(D_METHOD("is_valid"), &Sink::is_valid);
  ClassDB::bind_method(D_METHOD("flush"), &Sink::flush);
  ClassDB::bind_method(D_METHOD("close"), &Sink::close);
}
