#include "sinks/memory_sink.hpp"

#include <cstring>
#include <limits>

#include <godot_cpp/core/class_db.hpp>

using namespace binot;

bool MemorySink::write(const uint8_t* _data, const size_t _size) {
  if (_size == 0)
    return true;

  const size_t needed = this->written + _size;
  if (needed > this->capacity) {
    // grow geometrically so repeated flushes do not reallocate
    // and copy the whole buffer every time
    size_t target = this->capacity == 0 ? 4096 : this->capacity;
    while (target < needed) {
      if (target > std::numeric_limits<size_t>::max() / 2) {
        target = needed;
        break;
      }
      target *= 2;
    }

    if (this->data.resize(static_cast<int64_t>(target)) != 0)
      return false;
    this->capacity = target;
  }

  std::memcpy(this->data.ptrw() + this->written, _data, _size);
  this->written = needed;
  return true;
}

bool MemorySink::flush() {
  return true;
}

void MemorySink::close() { /* emtpy */ }

int64_t MemorySink::get_size() const {
  return static_cast<int64_t>(this->written);
}

void MemorySink::clear() {
  this->data.clear();
  this->capacity = 0;
  this->written = 0;
}

godot::PackedByteArray MemorySink::get_data() const {
  return this->data.slice(0, static_cast<int64_t>(this->written));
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
