#include "sources/memory_source.hpp"

#include <algorithm>
#include <cstring>

#include <godot_cpp/core/class_db.hpp>

using namespace binot;

MemorySource::MemorySource(const godot::PackedByteArray& _data)
  : data(_data) { /* empty */ }

bool MemorySource::is_valid() const {
  return true;
}

int64_t MemorySource::read(uint8_t* dst, const int64_t max_bytes) {
  if (max_bytes <= 0)
    return 0;

  const int64_t available = this->get_length() - this->position;
  if (available <= 0)
    return 0;

  const int64_t count = std::min(max_bytes, available);
  if (dst != nullptr && count > 0)
    std::memcpy(dst, this->data.ptr() + this->position, static_cast<size_t>(count));

  this->position += count;
  return count;
}

bool MemorySource::seek(const int64_t new_position) {
  if (new_position < 0 || new_position > this->get_length())
    return false;
  this->position = new_position;
  return true;
}

int64_t MemorySource::tell() const {
  return this->position;
}

int64_t MemorySource::get_length() const {
  return this->data.size();
}

void MemorySource::close() { /* empty */ }

int64_t MemorySource::get_size() const {
  return this->data.size();
}

int64_t MemorySource::get_position() const {
  return this->position;
}

godot::PackedByteArray MemorySource::get_data() const {
  return this->data;
}

void MemorySource::set_data(const godot::PackedByteArray& _data) {
  this->data = _data;
  this->position = 0;
}

void MemorySource::clear() {
  this->data.clear();
  this->position = 0;
}

godot::Ref<MemorySource> MemorySource::create(
  const godot::PackedByteArray& _data
) {
  return godot::Ref<MemorySource>(memnew(MemorySource(_data)));
}

void MemorySource::_bind_methods() {
  using godot::ClassDB;
  using godot::D_METHOD;

  ClassDB::bind_method(D_METHOD("get_size"), &MemorySource::get_size);
  ClassDB::bind_method(D_METHOD("get_position"), &MemorySource::get_position);
  ClassDB::bind_method(D_METHOD("get_data"), &MemorySource::get_data);
  ClassDB::bind_method(D_METHOD("set_data", "data"), &MemorySource::set_data);
  ClassDB::bind_method(D_METHOD("clear"), &MemorySource::clear);

  ClassDB::bind_static_method(
    get_class_static(),
    D_METHOD("create", "data"),
    &MemorySource::create,
    godot::PackedByteArray()
  );
}
