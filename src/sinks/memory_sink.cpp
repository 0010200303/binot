#include "sinks/memory_sink.hpp"

#include <cstring>

#include <godot_cpp/core/class_db.hpp>

using namespace binot;

bool MemorySink::write(const uint8_t* _data, const size_t _size) {
  if (_size == 0)
    return true;

  const int64_t old_size = this->data.size();
  if (this->data.resize(old_size + static_cast<int64_t>(_size)) != 0)
    return false;

  std::memcpy(this->data.ptrw() + old_size, _data, _size);
  return true;
}

bool MemorySink::flush() {
  return true;
}

void MemorySink::close() { /* emtpy */ }

int64_t MemorySink::get_size() const {
  return this->data.size();
}

void MemorySink::clear() {
  this->data.clear();
}

godot::PackedByteArray MemorySink::get_data() const {
  return this->data;
}

const uint8_t* MemorySink::get_pointer() const {
  return this->data.ptr();
}

godot::Ref<MemorySink> MemorySink::create() {
  return godot::Ref<MemorySink>(memnew(MemorySink()));
}

void MemorySink::_bind_methods() {
  using godot::ClassDB;
  using godot::D_METHOD;

  ClassDB::bind_method(D_METHOD("get_size"), &MemorySink::get_size);
  ClassDB::bind_method(D_METHOD("clear"), &MemorySink::clear);
  ClassDB::bind_method(D_METHOD("get_data"), &MemorySink::get_data);
}
